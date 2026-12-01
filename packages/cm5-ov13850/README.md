# CM5 OV13850 package inputs

The camera board sources and calibrations live in `ArmBianOS/packages/bsp/dshanpi-a1-cm5/ov13850`. The package builder compiles the five-frame denoiser for AArch64. The release meta-package pins the camera and platform packages together.

The vendor directory retains the RK3576 Buildroot ISP39 library and its companion three-camera service as gzip-compressed, SHA-256-locked ARM64 inputs. The program implements the stream start/stop handling in `rkaiq_3A_server.cpp` in the board source tree. The vendor notice is installed in the binary package. Build with `build.sh /path/to/ArmBianOS /path/to/output YYYY.MM.DD-N`. The builder needs GNU AArch64 GCC (native or cross), dpkg-dev and xz-utils.
