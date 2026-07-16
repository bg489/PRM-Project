# Cấu hình gửi email khi deploy

Backend hỗ trợ bốn chế độ qua biến `EMAIL_TRANSPORT`:

- `AUTO`: ưu tiên Google Apps Script, sau đó Brevo API, cuối cùng là SMTP.
- `GOOGLE_APPS_SCRIPT`: dùng Gmail qua một Apps Script Web App bằng HTTPS.
- `BREVO_API`: luôn gửi qua Brevo HTTPS API.
- `SMTP`: luôn gửi qua Nodemailer SMTP.

Không đưa API key, SMTP key, App Password hoặc file `.env` lên Git.

## Cách khuyên dùng khi không tạo được Brevo: Google Apps Script + Gmail

Cách này không cần Gmail App Password và không dùng SMTP. Render gọi Apps Script
qua HTTPS cổng 443; Apps Script gửi email bằng chính tài khoản Google của bạn.

### 1. Tạo khóa bí mật

Chạy tại máy của bạn:

```powershell
node -e "console.log(require('crypto').randomBytes(32).toString('hex'))"
```

Lưu kết quả để dùng ở hai nơi bên dưới. Không gửi khóa này cho người khác.

### 2. Tạo Google Apps Script

1. Mở https://script.google.com và chọn **New project**.
2. Xóa code mẫu, copy toàn bộ nội dung file `google-apps-script/Code.gs` vào
   `Code.gs`, sau đó lưu lại.
3. Mở **Project Settings > Script Properties > Add script property**.
4. Đặt tên property là `API_SECRET`; value là khóa bí mật vừa tạo.
5. Quay lại Editor, chọn hàm `authorizeMailAccess` rồi bấm **Run**.
6. Chọn tài khoản Gmail và cấp quyền gửi email khi Google hỏi.

### 3. Deploy Apps Script thành Web App

1. Chọn **Deploy > New deployment**.
2. Chọn loại **Web app**.
3. Đặt **Execute as** thành **Me**.
4. Đặt **Who has access** thành **Anyone**.
5. Bấm **Deploy** và copy URL kết thúc bằng `/exec`.

Không dùng URL `/dev`, vì URL đó chỉ dành cho người có quyền chỉnh sửa script.
Mỗi khi sửa `Code.gs`, vào **Deploy > Manage deployments > Edit**, chọn
**New version** rồi deploy lại.

### 4. Cấu hình Render

Trong Render service, mở **Environment** và thêm:

```env
EMAIL_TRANSPORT=GOOGLE_APPS_SCRIPT
GOOGLE_APPS_SCRIPT_URL=https://script.google.com/macros/s/your-deployment-id/exec
GOOGLE_APPS_SCRIPT_SECRET=your-64-character-secret
GOOGLE_APPS_SCRIPT_TIMEOUT_MS=20000
EMAIL_FROM_NAME=Productivity Manager
```

`GOOGLE_APPS_SCRIPT_SECRET` phải giống chính xác property `API_SECRET`. Các biến
SMTP Gmail cũ có thể giữ lại, nhưng sẽ không được sử dụng khi transport là
`GOOGLE_APPS_SCRIPT`.

### 5. Kiểm tra

1. Mở URL Apps Script `/exec` trong trình duyệt. Kết quả phải là JSON có
   `"ok":true` và `remainingQuota`.
2. Redeploy/restart backend trên Render.
3. Thử đăng ký bằng email chưa có trong hệ thống và xem **Apps Script >
   Executions** nếu email không tới.

Tài khoản Gmail cá nhân hiện có giới hạn khoảng 100 người nhận mỗi ngày; đủ cho
demo nhưng không phù hợp hệ thống gửi email khối lượng lớn.

## Cách 1: Giữ Gmail SMTP và chuyển sang host cho phép SMTP

Cấu hình này dùng được trên host/gói cho phép kết nối SMTP ra cổng 587, ví dụ
Render trả phí hoặc Railway Pro. Railway Free, Trial và Hobby không hỗ trợ SMTP.

```env
EMAIL_TRANSPORT=SMTP
EMAIL_FROM_NAME=Productivity Manager
EMAIL_FROM_ADDRESS=youraccount@gmail.com
EMAIL_FROM=Productivity Manager <youraccount@gmail.com>

SMTP_HOST=smtp.gmail.com
SMTP_PORT=587
SMTP_SECURE=false
SMTP_USER=youraccount@gmail.com
SMTP_PASSWORD=your-16-character-google-app-password-without-spaces
```

Sau khi cập nhật biến môi trường, redeploy/restart backend. Không đổi sang cổng
2525 với `smtp.gmail.com` vì Gmail không cung cấp SMTP trên cổng đó.

### Chuyển backend sang Railway Pro nhưng giữ database hiện tại

1. Tạo một service từ repository hiện tại và đặt **Root Directory** là `/backend`.
2. Đặt **Start Command** là `npm start` và **Healthcheck Path** là `/api/health`.
3. Copy các biến `DB_*`, `JWT_*`, SMTP và VNPay từ Render sang service mới. Không
   đưa file `.env` vào repository và không tự đặt `PORT`.
4. Tạo public domain cho service, rồi cập nhật `APP_PUBLIC_URL`,
   `VNPAY_RETURN_URL` và `VNPAY_IPN_URL` theo domain mới.
5. Mở `https://domain-moi/api/health`, sau đó thử gửi OTP và kiểm tra log.
6. Build lại Flutter vì `API_BASE_URL` được nhúng vào APK lúc build:

```powershell
flutter build apk --release --dart-define=API_BASE_URL=https://domain-moi/api
```

Giữ database MySQL hiện tại trong lần thử đầu giúp tránh phải chuyển dữ liệu. Chỉ
chạy `npm run migrate` khi dùng một database hoàn toàn mới; không chạy
`npm run seed` trên database đang có dữ liệu vì seed hiện tại có thao tác xóa dữ
liệu demo cũ.

Tài liệu Railway: https://docs.railway.com/deployments/monorepo và
https://docs.railway.com/networking/outbound-networking

## Cách 2A: Render Free + Brevo HTTPS API

Đây là lựa chọn khuyên dùng cho Render Free vì request đi qua HTTPS cổng 443.

1. Tạo tài khoản Brevo.
2. Vào **Settings > Senders, Domains & Dedicated IPs** và xác thực sender.
3. Tạo API key trong trang API keys.
4. Thêm các biến sau trong Render **Environment**:

```env
EMAIL_TRANSPORT=BREVO_API
BREVO_API_KEY=your-brevo-api-key
BREVO_API_URL=https://api.brevo.com/v3/smtp/email
BREVO_API_TIMEOUT_MS=15000
BREVO_SENDER_NAME=Productivity Manager
BREVO_SENDER_EMAIL=your-verified-sender@example.com
EMAIL_FROM_NAME=Productivity Manager
EMAIL_FROM_ADDRESS=your-verified-sender@example.com
```

`BREVO_SENDER_EMAIL` phải là địa chỉ đã xác thực trong Brevo. Sau khi lưu biến,
redeploy backend và thử đăng ký bằng một email chưa tồn tại.

## Cách 2B: Render Free + Brevo SMTP cổng 2525

Cách này vẫn sử dụng Nodemailer. Tạo **SMTP key** trong Brevo; không dùng API key
làm `SMTP_PASSWORD`.

```env
EMAIL_TRANSPORT=SMTP
EMAIL_FROM_NAME=Productivity Manager
EMAIL_FROM_ADDRESS=your-verified-sender@example.com
EMAIL_FROM=Productivity Manager <your-verified-sender@example.com>

SMTP_HOST=smtp-relay.brevo.com
SMTP_PORT=2525
SMTP_SECURE=false
SMTP_USER=your-brevo-smtp-login
SMTP_PASSWORD=your-brevo-smtp-key
```

Nếu cổng 2525 bị chặn tại host cụ thể, dùng cách HTTPS API ở trên.

## Kiểm tra

Kiểm tra backend trước:

```text
GET https://your-backend-domain/api/health
```

Sau đó gửi yêu cầu đăng ký và xem log backend. Kết quả thành công trả HTTP 202.
Nếu gửi email thất bại, backend xóa yêu cầu xác thực và trả HTTP 503 thay vì để
giao diện chờ vô hạn nhiều phút.
