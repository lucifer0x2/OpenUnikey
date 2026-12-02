# OpenUnikey

Bộ gõ tiếng Việt cho macOS dùng ukengine, engine của x-unikey (Phạm Kim Long) lấy
từ fcitx5-unikey. Gõ trực tiếp, không gạch chân: app bắt phím bằng `CGEventTap`, xoá
phần chữ cần sửa rồi gõ lại bằng ký tự Unicode dựng sẵn. Cách gửi phím tham khảo
[OpenKey](https://github.com/tuyenvm/OpenKey). Luồng gõ qua bộ gõ InputMethodKit vẫn
còn, bật bằng tuỳ chọn lúc build (xem [bên dưới](#tuỳ-chọn-build-gõ-bằng-bộ-gõ-inputmethodkit)).

## Tính năng

- Kiểu gõ Telex, VNI và Simple Telex; bỏ dấu tự do, bỏ dấu kiểu mới (oà, uý)
- Xử lý theo cả âm tiết: `dduocwj`, `nguowif` ra `được`, `người`
- Kiểm tra chính tả và tự khôi phục từ không phải tiếng Việt (`windows`, `text`)
- Biểu tượng V/E trên thanh menu; nhấp trái để chuyển, nhấp phải để mở menu
- Phím chuyển V/E: Control + Shift (nhấn rồi thả) hoặc Option + Z
- Sửa lỗi gợi ý trên thanh địa chỉ trình duyệt bằng ký tự đệm (Chrome, Edge, Arc, Brave,
  Safari, Firefox…)
- Beta: nút chuột 4/5 chuyển Space phải/trái (bật trong Tuỳ chọn). Từ macOS 27 dùng cú
  vuốt trackpad giả nên bấm ngược giữa lúc trượt vẫn quay lại ngay; tốc độ trượt chỉnh bằng
  `defaults write io.github.openunikey spaceSwipeVelocity -int N` (mặc định 15, lớn hơn là
  nhanh hơn). macOS cũ hơn dùng Control + mũi tên
- Khởi động cùng macOS

## Cấu trúc

| Thư mục | Vai trò |
|---|---|
| `Sources/VietCore/ukengine` | ukengine vendored từ fcitx5-unikey (xem README trong thư mục) |
| `Sources/VietCore/engine` | Lớp bọc ukengine: cấu hình, đổi UTF-8 sang UTF-16 |
| `Sources/VietCore/tap` | Event tap trên luồng riêng, gửi Backspace và ký tự Unicode |
| `Sources/VietCore/im` | Xử lý phím cho bộ gõ InputMethodKit (tuỳ chọn build), dùng chung engine với tap |
| `Sources/VietCore/api` | C API (`include/VietCore.h`) cho Swift |
| `Sources/OpenUnikey` | App thanh menu (AppKit): icon V/E, menu, cài đặt, quyền; `ModeSwitch` chọn luồng gõ theo tuỳ chọn build |
| `Sources/OpenUnikeyIM` | Bộ gõ InputMethodKit (tuỳ chọn build), cài vào `~/Library/Input Methods` hoặc `/Library/Input Methods` |
| `Sources/OpenUnikeyShared` | Cấu hình gõ, thay chữ, danh sách trình duyệt, định danh và đổi nguồn nhập dùng chung |
| `Tests/VietCoreTests` | Test gõ Telex/VNI qua C API |

## Build và chạy

```bash
swift test
./scripts/build-app.sh
open build/OpenUnikey.app
```

Lần đầu chạy, cấp quyền tại System Settings → Privacy & Security → Accessibility.

### Tuỳ chọn build: gõ bằng bộ gõ InputMethodKit

Mặc định event tap của app gõ chữ. Build với `--imk` (hoặc biến môi trường
`OPENUNIKEY_IMK=1`, `Package.swift` đọc biến này) thì app giao việc gõ cho bộ gõ
InputMethodKit `OpenUnikeyIM`:

```bash
./scripts/build-app.sh --imk
./scripts/build-input-method.sh
open build/OpenUnikey.app
```

Khác với bản mặc định:

- Tiếng Việt / tiếng Anh là nguồn nhập của macOS: "OpenUnikey" gõ tiếng Việt, ABC gõ
  tiếng Anh. Biểu tượng V/E theo nguồn đang chọn; nhấp trái và phím chuyển là đổi nguồn
  (Control + Space hay phím 🌐 của macOS cũng được).
- Event tap của app không gõ gì, chỉ bắt phím chuyển khi đang ở nguồn khác để chọn lại
  OpenUnikey. Quyền Accessibility chỉ cần cho phím đó và chuột; bộ gõ không cần quyền
  này để thay chữ.
- Bộ gõ nhận phím ngay trong app đích, nên gõ được cả ở cửa sổ WindowServer giao phím
  thẳng, không qua event tap nào (ViewBridge, ví dụ bản Claude đóng gói trong ReClaude).
  Nó thay chữ bằng `insertText` với vùng thay thế của client, không gửi phím xoá bất
  đồng bộ. Trong cửa sổ ViewBridge tap có thể không thấy phím chuyển; khi ấy dùng
  Control + Space hoặc phím 🌐.
- Trên macOS 27 luồng này chạy thiếu ổn định, nên không còn là mặc định.

`build-input-method.sh` đăng ký và chọn bộ gõ sau khi cài. Lần đầu mặc định cài vào
`~/Library/Input Methods`; nếu đã có bản ở `/Library/Input Methods`, build lại
giữ vị trí đó (cần sudo). Dùng `--system` để chọn rõ bản system, hoặc `--user` để
chuyển về bản user. Script in đường dẫn đã cài và chỉ giữ một bản. Bộ gõ nhận thay
đổi cài đặt của app (kiểu gõ, chính tả, phím chuyển, sửa gợi ý trình duyệt) ngay trong
client đang dùng; chỉ đổi cấu hình engine mới ngắt từ đang gõ.

Bản system đã được người dùng xác nhận gõ được sau khi Quit/mở lại app đích.
Khi đổi vị trí user/system, app đang mở có thể giữ kết nối IMK cũ. Thử đổi ABC →
OpenUnikey trước; nếu một app vẫn không nhận bộ gõ, Quit rồi mở lại app đó. Nếu
vẫn kẹt sau khi chuyển vị trí, đăng xuất/đăng nhập lại là bước dự phòng; không cần
mặc định reboot hay đóng mọi app. Script không tự force-quit các app đích. Xem
`tasks/password-field-input.md` để biết kết quả thử Secure Input và giới hạn.

Quay lại event tap: build lại app không có `--imk` rồi gỡ bộ gõ. Bản mặc định không
dùng bộ gõ; nếu bộ gõ còn cài và nguồn "OpenUnikey" được chọn, app tự chuyển về bàn
phím (ABC) để hai bên không cùng sửa một từ.

```bash
./scripts/build-app.sh
./scripts/build-input-method.sh --uninstall
open build/OpenUnikey.app
```

### Giữ quyền Accessibility khi build lại

Ký ad-hoc thì macOS nhận diện app bằng mã băm của file chạy, nên mỗi lần build là
một app mới và phải cấp lại quyền. Ký bằng chứng chỉ thì macOS nhận diện theo chứng
chỉ cộng bundle ID, nên quyền được giữ. Tạo chứng chỉ tự ký một lần:

1. Mở Keychain Access → menu Keychain Access → Certificate Assistant → Create a Certificate…
2. Name: `OpenUnikey Dev`, Identity Type: Self Signed Root, Certificate Type: Code Signing → Create.

Từ đó `scripts/build-app.sh` và `scripts/run-harness.sh` tự ký bằng chứng chỉ này
(kiểm tra bằng `scripts/signing-identity.sh`). Thiếu chứng chỉ thì build báo lỗi,
trừ khi đặt `ALLOW_ADHOC=1`. `build-app.sh` tự tắt OpenUnikey đang chạy trước khi
thay app. Cấp quyền lại một lần cuối cho bản ký mới là xong. Nếu quyền cũ bị kẹt:

```bash
tccutil reset Accessibility io.github.openunikey
```

### Event tap không được làm treo input

Event tap chủ động nằm trên đường đi của mọi phím bấm, nên nếu nó ngừng trả lời
thì cả hệ thống bị treo input. OpenUnikey phòng chuyện này bằng cách:

- chỉ nghe phím (keyDown, flagsChanged); click chuột theo dõi bằng monitor thụ động;
- dừng tap ngay khi mất quyền Accessibility (kiểm tra mỗi giây và khi danh sách quyền đổi);
- khi macOS báo tap timeout 2 lần trong 10 giây, tap tự dừng và chờ 15 giây, gấp đôi
  sau mỗi lần lặp lại (tối đa 8 phút). Sự kiện này được ghi log `OpenUnikey:`.

Phím gõ trong lúc tap bị macOS tắt không tới engine, nên khi tap được bật lại engine quên
từ đang gõ thay vì sửa tiếp một từ mà màn hình không còn giống.

## Kiểm thử với văn bản dài

```bash
scripts/fetch-corpus.sh                 # tải bài Wikipedia tiếng Việt vào Tests/Corpus
swift run -c release typing-check Tests/Corpus/*.txt
swift run -c release typing-check --method vni --tone vowel Tests/Corpus/*.txt
```

`typing-check` chạy headless: đổi văn bản ra phím Telex/VNI, gõ qua engine rồi so
từng từ (bỏ qua khác biệt vị trí dấu như hòa/hoà). `--interrupt N` mô phỏng gõ dở
một từ, Space, Backspace rồi gõ tiếp, cứ mỗi N từ một lần.

Kiểm thử đầu cuối qua event tap thật (cần OpenUnikey đang chạy ở chế độ V, và cấp
quyền Accessibility cho `build/TypingHarness.app` một lần):

```bash
scripts/run-harness.sh --limit 20 --corpus "$PWD/Tests/Corpus/wiki-Phở.txt"
scripts/run-harness.sh --web --delay 3 --corpus "$PWD/Tests/Corpus/wiki-Hà_Nội.txt"
scripts/run-harness.sh --interrupt 3 --corpus "$PWD/Tests/Corpus/wiki-Phở.txt"
```

Harness gõ vào cửa sổ riêng (AppKit hoặc WebKit với `--web`) và dừng ngay khi mất focus.
Để thử trong Chromium, mở một phiên Chrome riêng (profile tạm) rồi gõ vào đó:

```bash
PID=$(scripts/chromium-test-page.sh prosemirror)   # hoặc textarea, editable
scripts/run-harness.sh --external "$PID" --corpus "$PWD/Tests/Corpus/wiki-Phở.txt"
kill "$PID"
```

`--switch-check` kiểm tra Control+Shift, `--mouse-check` kiểm tra nút chuột 4/5.
`--hid` gửi phím qua tầng HID như bàn phím thật, `--hold MS` giữ mỗi phím một lúc.

Lỗi chỉ gặp khi gõ tay thì bật log phím. Log ghi mọi phím gõ ở chế độ V, giữ trong RAM
và ghi vào `~/Library/Logs/OpenUnikey/keys.log` mỗi 10 phút và khi Quit (quá 20 MB thì
chuyển sang `keys.log.1`). Log chạy liên tục tới khi tắt:

```bash
defaults write io.github.openunikey keyLogging -bool true   # rồi mở lại app
defaults delete io.github.openunikey keyLogging             # tắt, rồi mở lại app
```

## Giấy phép

GNU GPL phiên bản 2 trở lên (xem `LICENSE`). ukengine © 2000-2005 Phạm Kim Long,
giấy phép LGPL-2.0-or-later, có một chỉnh sửa ghi trong `Sources/VietCore/ukengine/README.md`.
Cách tạo cú vuốt dock swipe giả (`Sources/VietCore/tap/dock_swipe.cpp`) dựa trên phần
dịch ngược của [InstantSpaceSwitcher](https://github.com/jurplel/InstantSpaceSwitcher) (MIT)
và [iss](https://github.com/joshuarli/iss) (0BSD).
