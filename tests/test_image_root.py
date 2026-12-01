from pathlib import Path
import subprocess
import tempfile
import unittest
import zlib

SCRIPT = Path(__file__).resolve().parents[1] / 'scripts/verify-image-root.py'


class ImageTests(unittest.TestCase):
    def make_root(self, root, boot_files, product='avaota-a1'):
        files = {
            'var/lib/dpkg/status': 'Package: avaota-a1-release-core\nStatus: install ok installed\nVersion: 2026.10.14-1\nDepends: dspi-config (= 1.0.3-1)\n\nPackage: dspi-config\nStatus: install ok installed\nVersion: 1.0.3-1\n',
            'usr/share/dspi-config/boards/avaota-a1/system.conf': 'apt_components=common avaota-a1\n',
            'usr/share/dspi-config/boards/avaota-a1/overlays.tsv': '',
            'etc/apt/sources.list.d/dshanpi.sources': 'URIs: https://apt.100ask.net\nSuites: noble-testing\nComponents: common avaota-a1\nSigned-By: /usr/share/keyrings/dshanpi-archive-keyring.gpg\n',
            'usr/share/keyrings/dshanpi-archive-keyring.gpg': 'test key bytes',
            'etc/armbian-release': 'BOARD=avaota-a1\n',
            **boot_files,
        }
        for name, contents in files.items():
            path = root / name.replace('avaota-a1', product)
            contents = contents.replace('avaota-a1', product)
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(contents)

    def test_cm5_requires_bootable_signed_kernel(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            product = 'dshanpi-a1-cm5'
            dtb = 'rockchip/rk3576-100ask-dshanpi-a1-cm5.dtb'
            self.make_root(root, {'boot/armbianEnv.txt': 'fdtfile=' + dtb,
                                  'boot/dtb/' + dtb: 'dtb'}, product)
            abi = '6.1.115-vendor-rk3576-dshanpi-a1-cm5'
            (root / 'lib/modules' / abi).mkdir(parents=True)
            boot = root / 'boot'
            (boot / 'boot.scr').write_bytes(b'script')
            (boot / ('vmlinuz-' + abi)).write_bytes(b'kernel')
            (boot / 'Image').symlink_to('vmlinuz-' + abi)
            hook = root / 'etc/kernel/postinst.d/initramfs-tools'
            hook.parent.mkdir(parents=True)
            hook.touch(mode=0o755)
            command = ['python3', str(SCRIPT), str(root), product, '2026.10.14-1']
            result = subprocess.run(command, capture_output=True, text=True)
            self.assertIn('missing CM5 boot file: uInitrd', result.stderr)
            payload = b'initramfs'
            header = bytearray(64)
            header[:4] = bytes.fromhex('27051956')
            header[30] = 3
            header[12:16] = len(payload).to_bytes(4, 'big')
            header[24:28] = zlib.crc32(payload).to_bytes(4, 'big')
            (boot / ('initrd.img-' + abi)).write_bytes(payload)
            (boot / 'uInitrd').write_bytes(header + payload)
            subprocess.run(command, check=True, capture_output=True)
            (boot / ('initrd.img-' + abi)).write_bytes(b'INITRAMFS')
            result = subprocess.run(command, capture_output=True, text=True)
            self.assertIn('differs from installed initramfs', result.stderr)

    def test_accepts_extlinux_boot_partition_layout(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            self.make_root(root, {
                'boot/extlinux/extlinux.conf': 'label Avaota\n  kernel /Image\n  fdt /dtb/allwinner/sun55i-t527-avaota-a1.dtb\n',
                'boot/dtb/allwinner/sun55i-t527-avaota-a1.dtb': 'test dtb bytes',
            })
            command = ['python3', str(SCRIPT), str(root), 'avaota-a1', '2026.10.14-1']
            subprocess.run(command, check=True, capture_output=True)
            (root / 'boot/extlinux/extlinux.conf').write_text(
                'label Avaota\n  fdt /dtb/allwinner/sun55i-t527-wrong.dtb\n')
            result = subprocess.run(command, capture_output=True, text=True)
            self.assertNotEqual(result.returncode, 0)
            self.assertIn('wrong boot device tree', result.stderr)

    def test_requires_actual_installed_cohort_and_board_payload(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            files = {
                'var/lib/dpkg/status': 'Package: dshanpi-r1-release-core\nStatus: install ok installed\nVersion: 2026.10.08-1\nDepends: dspi-config (= 1.0.2-1)\n\nPackage: dspi-config\nStatus: install ok installed\nVersion: 1.0.2-1\n',
                'usr/share/dspi-config/boards/dshanpi-r1/system.conf': 'apt_components=common dshanpi-r1\n',
                'usr/share/dspi-config/boards/dshanpi-r1/overlays.tsv': '',
                'etc/apt/sources.list.d/dshanpi.sources': 'URIs: https://apt.100ask.net\nSuites: noble\nComponents: common dshanpi-r1\nSigned-By: /usr/share/keyrings/dshanpi-archive-keyring.gpg\n',
                'usr/share/keyrings/dshanpi-archive-keyring.gpg': 'test key bytes',
                'etc/armbian-release': 'BOARD=dshanpi-r1\n',
                'boot/armbianEnv.txt': 'fdtfile=rockchip/rk3568-dshapi-r1.dtb\n',
                'boot/dtb/rockchip/rk3568-dshapi-r1.dtb': 'test dtb bytes',
            }
            for name, contents in files.items():
                path = root / name
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text(contents)
            command = ['python3', str(SCRIPT), str(root), 'dshanpi-r1', '2026.10.08-1']
            subprocess.run(command, check=True, capture_output=True)
            status = root / 'var/lib/dpkg/status'
            status.write_text(files['var/lib/dpkg/status'].replace('Version: 1.0.2-1', 'Version: 1.0.1-1'))
            result = subprocess.run(command, capture_output=True, text=True)
            self.assertNotEqual(result.returncode, 0)
            self.assertIn('missing or wrong dependency', result.stderr)
            status.write_text(files['var/lib/dpkg/status'])
            (root / 'boot/armbianEnv.txt').write_text('fdtfile=rockchip/wrong-board.dtb\n')
            result = subprocess.run(command, capture_output=True, text=True)
            self.assertNotEqual(result.returncode, 0)
            self.assertIn('wrong boot device tree', result.stderr)
            (root / 'boot/armbianEnv.txt').write_text(files['boot/armbianEnv.txt'])
            (root / 'boot/dtb/rockchip/rk3568-dshapi-r1.dtb').unlink()
            result = subprocess.run(command, capture_output=True, text=True)
            self.assertNotEqual(result.returncode, 0)
            self.assertIn('boot device tree is missing', result.stderr)


if __name__ == '__main__':
    unittest.main()
