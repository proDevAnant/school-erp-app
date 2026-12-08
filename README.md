# OM School ERP App — Student, Teacher, Admin (Flutter + PHP)

Ye app aapke purane **school-erp** website ke database se hi chalta hai. Website aur app ka data ek hi hai: teacher ne app se attendance lagayi to wo website par bhi dikhegi. Login bhi wahi email/password hain jo website par chalte hain.

---

## Part 1 — PHP API website par upload karein (5 minute)

Hostinger → **File Manager** → `public_html/school-erp/` ke andar ek naya folder **`api`** banayein, phir usme ye files daalein:

```
public_html/school-erp/api/index.php
public_html/school-erp/api/lib.php
public_html/school-erp/api/.htaccess
public_html/school-erp/api/handlers/common.php
public_html/school-erp/api/handlers/student.php
public_html/school-erp/api/handlers/academic.php
public_html/school-erp/api/handlers/admin.php
```

Purani website ki koi file badalni nahi hai. API pehli baar chalne par database mein sirf ek nayi table **`api_tokens`** banati hai (app login ke liye).

**Check karein:** browser mein kholein:
`https://aapki-website.com/school-erp/api/?action=school_info`
Agar `{"ok":true,"data":{"name":"..."}}` jaisa dikhe, to API chal rahi hai.

---

## Part 2 — App mein website ka link daalein

`lib/config.dart` kholein:
```dart
static const String appName = 'OM School';
static const String apiBase = 'https://aapki-website.com/school-erp/api/';
```
Aakhir mein `/` zaroor lagayein. App ka color login ke baad apne aap website ke theme (Admin → Settings) se aa jata hai.

**Logo:** `assets` folder mein `icon.png` (1024×1024), `icon_foreground.png` aur `splash.png` (transparent background) ko school ke logo se badal sakte hain. Naam same rakhein.

---

## Part 3 — Codemagic se APK banayein

1. Is folder ki saari files GitHub ki ek **private** repo mein upload karein (computer se, folder drag karke).
2. codemagic.io → **Add application** → repo chunein → **Flutter App**.
3. **Start new build** → workflow **Test APK** → 10–15 minute mein `app-release.apk` milegi.
4. Schools ko hamesha **Release APK (signed)** dein. Iske liye pehle wala `om_keystore.jks` hi Codemagic mein `om_keystore` naam se laga hona chahiye (ek keystore se saare apps sign ho sakte hain).

**Har naye school ka app:** `config.dart` mein naya `appName` + `apiBase`, `codemagic.yaml` mein naya `PACKAGE_ORG` (jaise `com.omenterprises.rbinter`), aur naya logo.

---

## App mein kya-kya hai

**Login screen:** Student / Teacher / Admin teen alag button. Galat type chunne par app bata deta hai ("Ye Teacher ka account hai").

**Student**
- Dashboard: attendance %, baaki homework, jama fees, aaj ka timetable, pichhla result, notice
- Attendance: mahine ka calendar (Present/Absent/Late rang se)
- Homework: list, vivaran, app se jawab likh kar jama karna
- Result: har exam ka subject-wise marksheet, %, grade, division (sirf published)
- Fees: fee structure, kitna jama / kitna baaki, har payment ki receipt
- Timetable (din ke hisaab se), Notice board, Profile, Password badalna

**Teacher**
- Dashboard: aaj ke period, meri classes, jaanchne wale homework
- Attendance lagana: class + tareekh, P/A/L/H ek tap mein, "Sab Present"
- Homework dena, hatana, kis student ne jama kiya dekhna
- Exam banana (ek subject ya class ke sabhi subjects), marks + remark bharna
- Mera timetable, notice post karna

**Admin**
- Dashboard: students/teachers, aaj/mahine ki fees, aaj ki attendance, haal ki payments
- Fees jama: student khojein → fee type (baaki amount apne aap) → discount/fine → mode → receipt
- Fees report, receipt dekhna / copy karke WhatsApp par bhejna
- Result publish / chhupana (switch se)
- Attendance, Exam & marks, Homework (sab teachers ke)
- Timetable: class-wise period jodna/hatana (time clash check ke saath)
- Notice (pin karna, kisko dikhe chunna)

## Suraksha
- Password website jaisa hi `password_verify` se check hota hai, app mein kabhi save nahi hota.
- Login ke baad phone mein sirf ek token rehta hai (120 din). Password badalne par baaki phones se logout.
- 8 baar galat password par 15 minute ka rok.
- Har API apna role check karti hai — student kabhi admin wala data nahi le sakta.
