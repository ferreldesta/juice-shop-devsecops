# Fase 2: GitHub Actions

## Langkah 0: Bersih-bersih dan setting repo

16 workflow upstream dihapus (git rm -r, satu commit) sebelum Actions dinyalakan. Kalau Actions dinyalakan duluan, semua workflow itu langsung jalan di push berikutnya. File lain di .github (ISSUE_TEMPLATE, FUNDING.yml, copilot-instructions.md) aman, karena Actions hanya mengeksekusi file .yml di .github/workflows/. File lain cuma dibaca UI GitHub dan tidak pernah memegang token.

Setting di Settings > Actions > General:
- Allow selected actions: hanya action buatan GitHub. Action pihak ketiga ditambah satu per satu saat dibutuhkan.
- Require actions to be pinned to a full-length commit SHA: dinyalakan.
- Verified creators: tidak dicentang.
- Fork PR: approval untuk semua external contributor.
- Workflow permissions: read repository contents, Actions tidak boleh approve PR.

### Kenapa sha_pinning_required lebih kuat dari disiplin manual
Disiplin manual harus benar setiap kali, oleh setiap orang. Setting ini ditegakkan platform: contributor baru, snippet copy-paste dari docs, atau PR yang diam-diam mengganti sha jadi tag langsung ditolak saat run. SHA menunjuk satu isi yang pasti dan tidak bisa dipindah, tag bisa dipindah.

Batasnya: yang dicek hanya format baris uses:. Kalau di dalam action ada docker pull :latest atau download script, bagian itu tetap tidak ter-pin.

### Kenapa verified creators tidak dicentang
Verified artinya GitHub sudah memverifikasi identitas publisher (misalnya organisasi dengan domain terverifikasi), bukan semua orang bisa dapat. Tapi label itu tidak menjamin kodenya aman, dan tidak menjamin akun publisher tidak dibobol. Kalau dicentang, allowlist langsung melebar ke ribuan action yang belum kubaca. Itu melanggar least privilege.

### Kenapa fork PR perlu approval
Di event pull_request dari fork, penyerang bisa mengubah file workflow atau package.json (postinstall) di PR-nya, dan versi itulah yang jalan. Yang dia dapat hanya kodenya jalan di runner. Yang tidak dia dapat: secrets, GITHUB_TOKEN yang bisa write (dipaksa read-only), dan akses untuk merusak repo.

Jadi risiko nyatanya penyalahgunaan runner: crypto mining, batu loncatan untuk menyerang pihak lain, atau menghabiskan kuota. Approval mencegah kode orang asing jalan sama sekali sebelum dibaca manusia.

Pencurian secret jadi nyata di pull_request_target, karena event itu jalan di konteks repo-ku dengan secrets (pwn request).
