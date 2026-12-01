---
record_id: CR-2026-12-01-a1-ov13850-image-release
date: 2026-12-01
repository: dshanpi-build
requirements:
  - REQ-A1-OV13850-IMG-20261201-001
---

# DShanPI A1 GNOME and CLI image prerelease

## 需求与范围

Publish the board-tested GNOME r2 image and a companion CLI image for the original DShanPI A1. The image tag is `dshanpi-a1-2026.12.01-1`. Both variants use the signed Noble platform DEBs from `2026.11.30-1`. The GNOME edition includes the CSI3 OV13850 profile and idle power defaults. Other boards and APT channels are outside this image release.

## 业务逻辑

The image-specific lock records the archive tag and title separately from the installed package cohort. The CLI variant upgrades the prior public CLI image to the signed core meta-package and BSP. The desktop variant preserves the exact raw image tested on eMMC. The optional OV13850 package depends on the desktop meta-package. The release notes direct camera users to the GNOME download.

## 流程

```mermaid
flowchart TD
    A[Verify signed package indexes and exact base image hashes] --> B[Assemble CLI and verify GNOME r2]
    B --> C{Image and first-login checks pass}
    C -->|Yes| D[Prepare two XZ archives and four metadata assets]
    C -->|No| F[Stop and inspect the failing candidate]
    D --> E[Publish prerelease and verify public asset hashes]
    E -->|Different bytes on same tag| F
```

## 安全与失败分支

The controlled local builder runs the repository publisher. Reject a conflicting tag, mismatched package hash or a compressed payload that expands to a different image. A partial draft can resume after its existing asset hashes match. The public lock contains source and package identifiers only.

## 测试报告

| 类型 | 命令/检查 | 结果 | 证据 |
| --- | --- | --- | --- |
| Static | `python3 scripts/image-release.py validate dshanpi-a1 products/dshanpi-a1/image-releases/2026.12.01-1.lock.json` | PASS — valid CLI and desktop plan | Image release lock |
| Package | Verify Noble InRelease, package indexes and the detached signature on the November 30 product manifest. Compare the selected local DEB hashes with the signed records. | Matched the installed platform cohort | `package-SHA256SUMS` and the lock's manifest URL |
| Image | Run `scripts/verify-image.sh dshanpi-a1 2026.11.30-1 IMAGE.img` for both images and verify both XZ archives against the locked raw hashes | Exact platform dependencies and image checksums matched | `release-provenance.json` |
| Hardware | Boot GNOME r2 from eMMC, run `a1cam ov13850.jpg` on CSI3, decode the JPEG, and check the restored capture format | 4224 × 3136 JPEG and 2112 × 1568 NV12 preview after capture | Desktop raw SHA-256 in the lock |
| Hardware | Leave GNOME idle past the former 900-second timeout. Query the session idle duration, SSH connectivity and kernel suspend counters | 999 seconds idle, SSH reachable, zero suspend transitions | Desktop raw SHA-256 in the lock |
| Public delivery | Download all six release assets anonymously and recompute their SHA-256 values. Compare the tag commit, bytes and release state with the image lock. | PASS — both image archives and all four metadata files matched | [Public download verification](../../products/dshanpi-a1/image-releases/2026.12.01-1.public-validation.json) |

## 未完成项

The CLI image has filesystem, package, kernel and boot-file checks. A physical boot of the CLI image and a manual suspend/resume cycle are outside the hardware results of this release. The trunk images are published as a prerelease.

## 交付影响

The public ArmBianOS release carries the CLI and GNOME images, their checksums, the source lock and provenance. It references the matching public kernel headers from the signed APT repository.
