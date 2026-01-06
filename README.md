# UG67 OpenVPN TCP Setup (Milesight UG67 Compatible)

این ریپوزیتوری یک اسکریپت آماده می‌دهد تا روی Linux (Ubuntu/Debian) یک **OpenVPN Server با TCP** راه‌اندازی کنید که با **Milesight UG67** سازگار باشد، و همچنین بتوانید برای چند دستگاه فایل کلاینت بسازید؛ به‌طوری‌که **کلاینت‌ها همدیگر را ببینند** (`client-to-client`).

## ویژگی‌ها
- OpenVPN روی **TCP/1194**
- `client-to-client` فعال (کلاینت‌ها همدیگر را در شبکه VPN می‌بینند)
- سازگار با UG67: بدون `tls-crypt-v2` و بدون `data-ciphers` و بدون `AES-GCM`
- تولید فایل کلاینت `.ovpn` به‌صورت **inline** (CA/Cert/Key داخل فایل)
- کلید کلاینت‌ها **بدون پسورد** ساخته می‌شود (UG67 پسورد PEM را نمی‌پرسد)

## پیش‌نیازها
- Ubuntu/Debian با دسترسی sudo
- سرور با IP عمومی
- باز بودن پورت `1194/TCP` در فایروال/سکیوریتی‌گروپ

---

## نصب با یک دستور (بعد از آپلود روی GitHub)

1) این ریپو را در GitHub خودتان push کنید.

2) داخل `install.sh` مقدار `RAW_URL` را به ریپو خودتان تغییر دهید:

```bash
RAW_URL="https://raw.githubusercontent.com/sadrazkh/ug67-openvpn-tcp-setup/main/ug67_openvpn_tcp.sh"
```

3) سپس روی سرور اجرا کنید:

```bash
curl -fsSL https://raw.githubusercontent.com/sadrazkh/ug67-openvpn-tcp-setup/main/install.sh | sudo bash
```

این دستور فایل زیر را نصب می‌کند:
- `/usr/local/bin/ug67-openvpn`

---

## استفاده

### 1) راه‌اندازی سرور
```bash
sudo ug67-openvpn init
```

سرویس systemd:
```bash
openvpn-server@server
```

### 2) ساخت کلاینت‌ها
برای هر دستگاه یک فایل جدا بسازید:

```bash
sudo ug67-openvpn add-client ug67_1
sudo ug67-openvpn add-client ug67_2
```

فایل‌های خروجی:
- `/root/ug67_1_ug67_tcp.ovpn`
- `/root/ug67_2_ug67_tcp.ovpn`

### 3) ایمپورت روی Milesight UG67
در Web UI دستگاه:
- VPN → OpenVPN → Import
- Enable
- Status → VPN

---

## تست اینکه کلاینت‌ها همدیگر را می‌بینند
بعد از اتصال، هر کلاینت یک IP در رنج `10.8.0.0/24` می‌گیرد.  
اگر روی دستگاه امکان ping وجود داشته باشد، می‌توانید بین IPهای VPN ping کنید.

> اگر UG67 اجازه ping/ssh داخل تونل نمی‌دهد، همچنان می‌توانید از سمت سرور یا یک کلاینت لینوکسی دیگر مسیر را تست کنید.

---

## لاگ‌ها
```bash
systemctl status openvpn-server@server
journalctl -u openvpn-server@server -f
```

---

## نکات امنیتی
- فایل‌های `.ovpn` را مثل پسورد نگه دارید (کلید داخل فایل است).
- برای سخت‌گیری بیشتر می‌توان `tls-auth` اضافه کرد (معمولاً با UG67 سازگارتر از tls-crypt-v2 است).
