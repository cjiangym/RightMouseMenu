#!/usr/bin/env python3
"""Create the one-item RightMouseMenu feed and sign it with Sparkle."""
import argparse
import plistlib
import subprocess
from datetime import datetime, timezone
from email.utils import format_datetime
from pathlib import Path
from xml.etree import ElementTree as ET

SPARKLE = 'http://www.andymatuschak.org/xml-namespaces/sparkle'
ET.register_namespace('sparkle', SPARKLE)


def sparkle(name):
    return f'{{{SPARKLE}}}{name}'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('plist', type=Path)
    parser.add_argument('archive', type=Path)
    parser.add_argument('download_url')
    parser.add_argument('notes', type=Path)
    parser.add_argument('output', type=Path)
    parser.add_argument('--tools', required=True, type=Path)
    args = parser.parse_args()
    with args.plist.open('rb') as file:
        info = plistlib.load(file)
    accounts = {
        'com.stone.rightmousemenu': 'rightmousemenu-release',
        'com.stone.rightmousemenu.dev': 'rightmousemenu-dev',
    }
    bundle_id = info['CFBundleIdentifier']
    account = accounts[bundle_id]
    public_key = subprocess.check_output(
        [args.tools / 'generate_keys', '--account', account, '-p'], text=True
    ).strip()
    if public_key != info['SUPublicEDKey']:
        parser.error('The Keychain account does not match the public key embedded in the app.')
    if account == 'rightmousemenu-release' and not args.download_url.startswith(
        'https://github.com/w8y56f/RightMouseMenu/releases/download/'
    ):
        parser.error('Production updates must be hosted on RightMouseMenu GitHub Releases.')
    build = info['CFBundleVersion']
    if not build.isascii() or not build.isdecimal() or int(build) < 1:
        parser.error('CFBundleVersion must be a positive integer.')
    notes = args.notes.read_text().strip()
    if not notes:
        parser.error('Release notes must not be empty.')

    sign = [args.tools / 'sign_update', '--account', account]
    signature = subprocess.check_output([*sign, '-p', args.archive], text=True).strip()
    subprocess.run([*sign, '--verify', args.archive, signature], check=True)
    rss = ET.Element('rss', version='2.0')
    channel = ET.SubElement(rss, 'channel')
    ET.SubElement(channel, 'title').text = 'RightMouseMenu Updates'
    ET.SubElement(channel, 'link').text = info['SUFeedURL']
    ET.SubElement(channel, sparkle('bundleIdentifier')).text = bundle_id
    item = ET.SubElement(channel, 'item')
    ET.SubElement(item, 'title').text = f"RightMouseMenu {info['CFBundleShortVersionString']}"
    ET.SubElement(item, 'pubDate').text = format_datetime(datetime.now(timezone.utc))
    ET.SubElement(item, sparkle('version')).text = build
    ET.SubElement(item, sparkle('shortVersionString')).text = info['CFBundleShortVersionString']
    ET.SubElement(item, sparkle('minimumSystemVersion')).text = info['LSMinimumSystemVersion']
    ET.SubElement(item, 'description', {sparkle('descriptionFormat'): 'plain-text'}).text = notes
    ET.SubElement(item, 'enclosure', {
        'url': args.download_url,
        'length': str(args.archive.stat().st_size),
        'type': 'application/octet-stream',
        sparkle('edSignature'): signature,
    })
    ET.indent(rss)
    ET.ElementTree(rss).write(args.output, encoding='utf-8', xml_declaration=True)
    subprocess.run([*sign, args.output], check=True)
    subprocess.run([*sign, '--verify', args.output], check=True)


if __name__ == '__main__':
    main()
