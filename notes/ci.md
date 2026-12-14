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

## Langkah 1: security.yml dengan job gitleaks

Workflow pertamaku: .github/workflows/security.yml, satu job gitleaks. Dikerjakan di branch phase2/gitleaks lalu dibuka PR #1 ke master.

### Isi job
- Trigger: push hanya ke master, pull_request, dan workflow_dispatch. Push dibatasi ke master supaya PR tidak memicu dua run sekaligus.
- permissions: contents: read di level workflow.
- runs-on: ubuntu-24.04, bukan ubuntu-latest, supaya image runner tidak berganti diam-diam.
- Checkout di-pin SHA, fetch-depth: 0 untuk full history, persist-credentials: false supaya token tidak tertinggal di .git/config untuk step berikutnya.
- Install gitleaks dari release: curl -sSfL (gagal kalau HTTP error, ikuti redirect), sha256sum --check --ignore-missing, tar, lalu folder-nya ditulis ke GITHUB_PATH. GITHUB_PATH baru berlaku di step berikutnya.
- Scan dengan --redact dan --exit-code 2. Upload report sebagai artifact dengan if: always(), retention-days 7, dan if-no-files-found: error.

### Batas verifikasi checksum
File checksums diambil dari release yang sama dengan tarball. Kalau release-nya dibobol, penyerang bisa mengganti keduanya. Jadi verifikasi ini hanya melindungi dari file korup atau diubah di tengah jalan. Versi yang lebih kuat: tulis hash yang diharapkan langsung di workflow.

### Exit code: ada leak vs scanner rusak
Shell bash di Actions jalan dengan set -e, jadi script berhenti begitu ada perintah yang exit code-nya bukan 0, dan exit code itu tidak sempat dibaca. gitleaks ... || rc=$? membuat kegagalan itu dianggap sudah ditangani, lalu exit code-nya disimpan di rc.

Dengan --exit-code 2, leak memberi 2 dan error gitleaks tetap 1. Lewat case: 0 bersih, 2 ada leak (warning, job tetap hijau karena Fase 2 belum ada gate), nilai lain berarti scanner rusak dan job gagal (fail-closed). ::warning dan ::error itu workflow commands: runner membaca baris stdout yang formatnya khusus lalu menampilkannya sebagai anotasi di halaman run.

### Variabel huruf besar vs huruf kecil
Huruf besar itu environment variable, diwariskan ke program yang dijalankan (gitleaks dan curl bisa membacanya). GITLEAKS_VERSION dan REPORT_PATH didefinisikan di env: jadi berlaku di semua step. GITHUB_PATH dan RUNNER_TEMP disediakan GitHub. Huruf kecil (base, tarball, rc) itu variabel shell lokal, cuma hidup di satu blok run:, dan tidak bentrok dengan variabel sistem seperti PATH. Context runner tidak bisa dipakai di env level job.

### Workflow jalan sebelum di-merge
Saat PR dibuka, GitHub membuat merge commit percobaan di refs/pull/1/merge, lalu membaca workflow dari situ. master asli tidak tersentuh. Jadi kode diuji sebelum di-merge, itu inti CI. Ini juga alasan fork PR perlu approval: orang asing menjalankan versi workflow miliknya sendiri tanpa perlu di-merge. PR dari fork tidak bisa mengubah master, tapi bisa mengubah workflow di PR-nya sendiri. Tombol Run workflow untuk workflow_dispatch baru muncul setelah file-nya ada di master.

### Artifact bukan repo
File yang ditulis di runner tidak pernah masuk ke repo, apa pun path-nya. .gitignore hanya berlaku saat git add di laptop, dan workspace runner dibuang setelah job selesai. Yang bertahan cuma artifact, tersimpan terpisah dari repo dan hilang setelah retention-days. Workflow yang commit report balik ke repo butuh contents: write dan bisa memicu loop, jadi tidak kupakai. Report untuk portfolio di-download manual, dicek, lalu yang redacted di-commit bersama ringkasanku. Repo-ku public, dan artifact di repo public bisa di-download siapa saja yang login, jadi --redact wajib.

### CI tidak menemukan kunci Vagrant
Scan lokal di Fase 1 menemukan kunci SSH Vagrant, scan CI tidak. Ada 848 commit di clone lokalku yang tidak ada di master, termasuk commit kunci itu. Kunci itu hanya ada di history branch gh-pages. Clone lokalku dari mirror upstream, jadi punya semua branch. Ke GitHub-ku aku hanya push master. CI meng-clone dari repo GitHub-ku, bukan dari laptopku, jadi fetch-depth: 0 cuma berarti seluruh history yang ada di GitHub. Kalau gh-pages di-push dengan full history-nya, CI akan menemukan kunci itu.

Pelajarannya:
- CI hijau artinya repo GitHub-ku tidak punya leak baru. Bukan berarti kunci itu aman. Kunci itu tetap publik di gh-pages milik OWASP.
- Menghapus branch bukan pembersihan. Commit-nya sering masih bisa diakses lewat SHA, fork, atau ref PR.
- CI di PR hanya menjaga leak baru di ref yang di-checkout. Untuk semua branch dan seluruh history butuh posisi lain: job terjadwal dengan clone --mirror, atau secret scanning bawaan GitHub di sisi server.
- Field Link di report gitleaks dibangun dari URL remote saat scan. Report lokalku masih menunjuk ke repo lamaku. --redact hanya menyembunyikan secret, bukan metadata seperti nama repo atau akun.

### Rebase
git rebase master artinya pindahkan branch yang sedang aktif supaya berdiri di atas master. Yang dipindah branch-ku, master cuma jadi patokan. Commit di branch diputar ulang dan dapat SHA baru, jadi jangan rebase branch yang sudah di-push dan dipakai orang lain. Di tim, git fetch dulu lalu git rebase origin/master.

Kesalahan yang sempat terjadi: aku push dulu baru commit. git add dan git commit cuma bekerja di laptop, GitHub baru tahu setelah push. Akibatnya gh pr create gagal dengan No commits between master and phase2/gitleaks.

## Langkah 2: security.yml dengan job Semgrep

Di [PR #2](https://github.com/ferreldesta/juice-shop-devsecops/pull/2), aku menjalankan Semgrep dari image yang dipin ke digest. Satu scan menghasilkan JSON dan SARIF dalam artifact semgrep-report. Job lulus di PR dan setelah merge ke master.

Run pertama crash karena Semgrep tidak bisa menulis ke HOME di container. Crash itu mengembalikan kode 1, sama seperti scan yang menemukan temuan. Aku set HOME ke /tmp dan mengecek bahwa JSON dan SARIF sama-sama ada dan berisi sebelum menafsirkan kode 0 atau 1. Upload tetap dicoba saat scan gagal supaya report yang sempat dibuat bisa diperiksa.

### Engine terkunci, rules tidak
Digest mengunci image Semgrep dan SHA mengunci kodeku, tapi p/typescript dan p/owasp-top-ten diunduh dari registry setiap run. Jadi hasil scan bisa berubah padahal kodeku sama. Arah yang bahaya adalah temuan yang berkurang. Kalau rule SQLi hilang, pipeline tetap hijau dan bug-nya terkesan sudah diperbaiki. Solusinya vendoring: file rule disimpan di repo dan di-update lewat PR yang direview.

### Kalau image scanner-nya jahat
Mount readonly di /src mencegah image mengubah source. Dua hal masih bisa dilakukan:
- Membaca source lalu mengirimnya keluar, karena container punya akses internet. Dampaknya kecil di repo public, tapi di repo private ini kebocoran.
- Memalsukan report, karena /out bisa ditulis. JSON dan SARIF tanpa temuan plus exit 0 akan lolos, karena cek test -s hanya memastikan file ada dan berisi.

Digest tidak menolong kalau image sudah jahat sejak aku pin. Digest cuma menjamin isinya tidak berubah.

Dua masalah ini terhubung. Selama rules diunduh, container butuh internet. Kalau rules di-vendor, hasil scan lebih stabil dan container bisa jalan dengan --network none. Report palsu tetap tidak tercegah, jadi image-nya tetap harus dari sumber yang kupercaya.

### Untuk fase berikutnya
- Sebelum gate di Fase 3: pertimbangkan vendoring rules dan --network none.

## Langkah 3: job Trivy fs dan Trivy image

Di PR #4 aku menambah job trivy untuk trivy fs, lalu di PR #5 job trivy-image. Trivy di-install dari release dengan checksum, sama seperti gitleaks. trivy-action tidak kupakai karena action pihak ketiga memang diblokir di repo ini.

### Kenapa dipisah jadi dua job
trivy fs membaca dependency dari lock file, ditambah file konfigurasi dan secret di repo. trivy image membaca hasil build: paket Debian dari base image, node_modules di dalam image, dan metadata image. Build image makan waktu lebih lama (di run pertama job image sekitar 3 menit, job fs sekitar 1 menit). Dengan dua job, keduanya jalan paralel, dan kalau docker build gagal, scan fs tetap selesai.

### Lock file di CI
Repo ini tidak punya lock file. Upstream memakai package-lock=false, dan lock file yang kubuat di laptop kena .gitignore, jadi tidak ikut ke GitHub. Tanpa lock file trivy fs buta dan tetap exit 0, sama seperti scan pertama di Fase 1. Karena itu job membuat lock file sendiri dengan npm install --package-lock-only --ignore-scripts untuk root dan frontend, lalu test -s memastikan keduanya ada.

--ignore-scripts wajib. Tanpa flag itu, --package-lock-only tetap menjalankan postinstall milik root, yang di Juice Shop meng-install dan mem-build frontend. Job jadi lambat dan kode dependency ikut jalan di runner.

test -s cukup ditulis tanpa if karena bash di Actions jalan dengan set -e. Begitu test gagal, step langsung berhenti.

Dua run pertama gagal di step ini dengan npm error Cannot read properties of null (reading 'edgesOut'). npm bawaan runner versi 10, dan npm 10 crash saat membuat lock file frontend. npm 11 dan 12 tidak. Aku menambah actions/setup-node dengan Node 24, sama dengan Dockerfile, dan Node 24 membawa npm 11. Tes lokal sempat lolos karena laptopku pakai npm 12. Tool yang tidak di-pin di runner bisa beda versinya dengan di laptop.

Error upload artifact di run itu cuma akibat, karena report tidak pernah dibuat. Kalau run merah, baca step merah yang paling atas dulu.

Supaya tahu Trivy benar-benar melihat, aku cek log-nya. Untuk fs, Number of language-specific files harus 2. Untuk image, Detected OS harus debian.

### Fail-closed: || rc=$? bukan || rc=0
|| membuat set -e tidak menghentikan step, karena kegagalannya dianggap sudah ditangani. rc=$? menyimpan exit code asli Trivy, jadi case bisa membedakan 0 bersih, 2 ada temuan, dan nilai lain berarti Trivy rusak.

Kalau ditulis || rc=0, rc selalu 0 dan case selalu mencetak No security findings walaupun Trivy menemukan CVE. Itu fail-open. Yang buta bukan Trivy, karena report-nya tetap berisi temuan, tapi job-nya. test -s di akhir hanya menangkap crash yang tidak sempat menulis report, bukan temuan.

### --image-src docker
Secara default Trivy mencari image berurutan di docker, containerd, podman, lalu remote. Kalau nama image salah ketik dan tidak ada di lokal, Trivy mencoba registry dan bisa memindai image orang lain yang kebetulan bernama sama. Report-nya tetap terlihat normal. Dengan --image-src docker, salah ketik langsung jadi error.

Tag image kubuat dari GITHUB_SHA supaya jelas image itu dari commit mana. Nama lengkapnya dioper ke step scan lewat GITHUB_ENV, jadi build dan scan pasti memakai nama yang sama.

### Secret di hasil build
Scanner secret di Trivy tetap kubiarkan aktif walaupun sudah ada gitleaks. Di trivy fs hasilnya dobel: kelima secret juga dilaporkan gitleaks (lib/insecurity.ts ketemu di nama lamanya, lib/insecurity.js). Di trivy image hasilnya berguna. Private key ditemukan juga di build/lib/insecurity.js, hasil kompilasi lib/insecurity.ts yang tidak ada di git, jadi gitleaks tidak bisa melihatnya. Artinya rahasia itu ikut terkirim di image yang dirilis.

Trivy menyensor isi secret di report, jadi artifact aman diunggah walaupun repo-ku public.

### Hasil berubah tanpa kode berubah
Temuan paket Debian di image turun dari 68 di Fase 1 menjadi 40, dengan base image debian 13.8. Dugaanku base image distroless sudah diperbarui sejak Fase 1, tapi ini belum kucek. Kalau benar, ini contoh bahwa rebuild yang membawa patch, scan ulang hanya mendeteksi.

### Untuk fase berikutnya
- Lock file dibuat ulang setiap run, jadi versi dependency yang dipindai bisa bergeser walaupun package.json tidak berubah.
- Gate Fase 3: --severity HIGH,CRITICAL dengan --exit-code 2. Temuan Debian tanpa fix ditangani per CVE di .trivyignore dengan exp.
- Private key di lib/insecurity.ts dipakai app saat jalan, jadi solusinya bukan .dockerignore. Kunci harus dimuat dari luar image saat runtime. Bahas di code review Fase 5.
- Perketat .dockerignore: infrastructure/, data/static/codefixes/, dan file spec masih ikut ke image.

## Langkah 4 — ZAP baseline

### Kapan aplikasi siap?

Container running belum berarti app siap. Aku pakai curl dari image ZAP di network internal yang sama untuk cek http://juice:3000/. Kalau sampai 12 percobaan belum dapat HTTP 200, job menampilkan 50 baris terakhir log Juice Shop lalu gagal sebelum scan. HTTP 200 hanya membuktikan halaman itu bisa diakses.

### Bukti rule beta berjalan

Di Fase 1, scan di network internal tetap menghasilkan report dan exit 2 walaupun ZAP gagal mengunduh pscanrulesBeta. Aku pindahkan instalasi ke Dockerfile.zap dan menjalankan baseline dengan -z "-silent" di network internal.

Tes lokal tetap exit 2. Yang aku cek di JSON adalah pluginid dari alert. Aku menemukan 10049, 10063, 10110 dan 90004. Keempatnya juga muncul di Zap.json dari artifact zap-report di [PR #6](https://github.com/ferreldesta/juice-shop-devsecops/actions/runs/48995077984) dan [master setelah merge](https://github.com/ferreldesta/juice-shop-devsecops/actions/runs/49216215190).

Perbedaan jumlah alert saja belum membuktikan rule mana yang jalan. Alert dengan ID rule beta membuktikan rule itu jalan pada target ini. Kalau nanti alert hilang, aku perlu cek apakah target berubah atau rule tidak dimuat.

### Exit code dan report

Aku simpan exit code dengan || rc=$?. Exit 1 berarti ada temuan FAIL, 2 berarti WARN tanpa FAIL, dan 3 berarti scan bermasalah. Job gagal untuk FAIL dan error. Kalau aku pakai || rc=0, semuanya terbaca bersih. Untuk exit 0 dan 2, test -s mengecek file ada dan tidak kosong. Teks hello world juga lolos walaupun bukan JSON yang valid.

### Untuk fase berikutnya

- Saat memperbarui image ZAP, cek lagi rule yang dimuat. Workflow saat ini belum memeriksa ID rule secara otomatis.
