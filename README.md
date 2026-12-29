<p align="center">
  <img src="icon.png" width="88" alt="Dermis">
</p>

<h1 align="center">Dermis · درمیس</h1>

<p align="center">
  A Persian skincare journal for Android<br>
  دفتر روزانه‌ی مراقبت از پوست به زبان فارسی
</p>

<p align="center">
  <a href="https://github.com/Jelofen1962/Dermis/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/Jelofen1962/Dermis?color=9270bb"></a>
  <img alt="Android 9 or newer" src="https://img.shields.io/badge/Android-9%2B-24202A">
  <a href="https://github.com/Jelofen1962/Dermis/actions/workflows/flutter-build.yml"><img alt="Flutter build" src="https://github.com/Jelofen1962/Dermis/actions/workflows/flutter-build.yml/badge.svg?branch=main"></a>
  <a href="https://github.com/Jelofen1962/Dermis/actions/workflows/model-export.yml"><img alt="Model export" src="https://github.com/Jelofen1962/Dermis/actions/workflows/model-export.yml/badge.svg?branch=main"></a>
</p>

<p align="center">
  <a href="#english">English</a> · <a href="#fa">فارسی</a> · <a href="https://github.com/Jelofen1962/Dermis/releases/latest">Download / دانلود</a> · <a href="TECHNICAL.md">Technical guide</a>
</p>

<p align="center">
  <img src="docs/screenshots/bloom-390-3.png" width="23%" alt="Welcome · آغاز">
  <img src="docs/screenshots/bloom-390-0.png" width="23%" alt="Home · خانه">
  <img src="docs/screenshots/bloom-390-1.png" width="23%" alt="Calendar · تقویم">
  <img src="docs/screenshots/bloom-390-2.png" width="23%" alt="Photo analysis · بررسی عکس">
</p>

<p align="center"><sub>Welcome · Home · Calendar · Photo analysis &nbsp; | &nbsp; آغاز · خانه · تقویم · بررسی عکس</sub></p>

<details>
<summary>Compact phone previews · پیش‌نمایش گوشی‌های کوچک</summary>
<p align="center">
  <img src="docs/screenshots/bloom-320-3.png" width="23%" alt="Welcome · آغاز">
  <img src="docs/screenshots/bloom-320-0.png" width="23%" alt="Home · خانه">
  <img src="docs/screenshots/bloom-320-1.png" width="23%" alt="Calendar · تقویم">
  <img src="docs/screenshots/bloom-320-2.png" width="23%" alt="Photo analysis · بررسی عکس">
</p>
</details>

## English

Dermis helps you compare photos over time and follow a morning and evening routine. It offers online, hybrid and offline photo scans and displays dates in the Solar Hijri calendar. The interface is in Persian. The screenshots above show sample data from the previous release.

### Install

[Download for most Android phones (ARM64)](https://github.com/Jelofen1962/Dermis/releases/latest/download/dermis-release-arm64-v8a.apk) · [All packages and checksums](https://github.com/Jelofen1962/Dermis/releases/latest)

1. Download the APK for your device. Choose `armeabi-v7a` for 32-bit ARM or `x86_64` for an Intel emulator.
2. Open the downloaded APK on Android 9 or newer. The AAB is for distribution tooling.
3. Create your local profile. Adding a profile photo is optional.
4. For photo measurements choose **دانلود مدل‌ها** on the first scan or in **فضای من**. The app shows the download size and required free space. Use Wi-Fi and keep the app open until the download finishes. The five models run offline after installation. Turn them off in **فضای من** to pause new measurements while keeping the files and saved scans.

The calendar and basic routine work without a download. You can also request a basic online plan from your answers alone.

> **Before updating** — Evaluation builds use temporary signing keys. Android may reject an update signed with a different key. Uninstalling clears local photos, history and plans. Export any reports you need first. PDFs cannot restore the journal.

### Your first week

- **Take a photo** in even light with your face centered. Select an area from the vertical controls or tap the eye to compare with the original. Lighting and camera angle affect the estimates. Dermis does not diagnose skin conditions.
- **Track a routine** by checking off morning and evening steps. The percentage on Home measures steps completed. You can turn on reminders for either period.
- **Compare two scans** in History. If you scan again within three hours, choose whether to replace the previous scan or keep both. Dismissing the prompt keeps both.

### Privacy and optional AI

History auto-save is on by default. Turn it off under **فضای من** to save scans individually. Photo previews, your profile and saved routines stay on the device. Live face coordinates are excluded from history.

Open **راهنمای مراقبت** from the analysis or your profile. Tap a dot or a region name on the Mirror result to read a localized observation. Open the morning and evening routine or the suggested products and tap a product for directions. The separate photo viewer retains the layer controls.

Under **فضای من**, switch on dark mode and choose how to scan.

- **کاملاً آنلاین** sends a resized JPEG and selected answers to Aimony after you confirm. You can get here from **فعلاً نه** on the download sheet. Uncheck the reminder box to see the offer next time.
- **نیمه‌آنلاین** uses downloaded models to measure the photo. Only measurements and selected answers go online when you confirm the plan.
- **روی گوشی** runs the scan offline and opens the local report. Online guidance remains a separate action.

Online scans use the configured Aimony connection automatically. No activation step is required. [Relay configuration](TECHNICAL.md#network-and-privacy)

<a id="fa"></a>
<div dir="rtl" lang="fa">

<h2>راهنمای فارسی</h2>

<p>با درمیس می‌توانید عکس‌هایتان را در طول زمان مقایسه کنید و برای مراقبت صبح و شب برنامه داشته باشید. در «فضای من» می‌توانید حالت تاریک و روش بررسی عکس را انتخاب کنید. تقویم برنامه شمسی است و تصویرهای بالا با داده‌های نمونه تهیه شده‌اند.</p>

<h3>نصب برنامه</h3>

<p><a href="https://github.com/Jelofen1962/Dermis/releases/latest/download/dermis-release-arm64-v8a.apk">دانلود برای بیشتر گوشی‌های اندرویدی</a> · <a href="https://github.com/Jelofen1962/Dermis/releases/latest">همه‌ی نسخه‌ها و فایل‌های بررسی صحت دانلود</a></p>

<ol>
<li>برای بیشتر گوشی‌ها نسخه‌ی <bdi>ARM64</bdi> مناسب است. برای گوشی‌های ۳۲ بیتی نسخه‌ی <bdi>armeabi-v7a</bdi> را انتخاب کنید.</li>
<li>فایل دانلودشده‌ی <bdi>APK</bdi> را روی اندروید ۹ یا بالاتر باز کنید.</li>
<li>نام خود را وارد کنید. افزودن عکس پروفایل اختیاری است.</li>
<li>برای بررسی عکس، «دانلود مدل‌ها» را بزنید. حجم دانلود و فضای لازم پیش از شروع نمایش داده می‌شوند. بهتر است از وای‌فای استفاده کنید و تا پایان دانلود برنامه را باز نگه دارید. بعد از دانلود، بررسی عکس آفلاین است.</li>
<li>در «فضای من» می‌توانید «مدل‌های بررسی عکس» را خاموش کنید. فایل‌ها و تاریخچه روی گوشی می‌مانند. استفاده از تقویم و برنامه‌ی پایه به دانلود نیاز ندارد.</li>
</ol>

<blockquote><strong>پیش از به‌روزرسانی</strong> به خاطر داشته باشید که نسخه‌های آزمایشی با کلید موقت امضا می‌شوند. اگر امضا تغییر کرده باشد، ممکن است نصب نسخه‌ی جدید روی نسخه‌ی قبلی ممکن نباشد. حذف برنامه، عکس‌های ذخیره‌شده در درمیس، تاریخچه و برنامه‌های مراقبتی را پاک می‌کند. پیش از حذف، گزارش‌های موردنیازتان را ذخیره کنید. بازیابی تاریخچه از روی گزارش امکان‌پذیر نیست.</blockquote>

<h3>شروع مراقبت</h3>

<ul>
<li><strong>بررسی عکس</strong> — در نور ملایم و از روبه‌رو عکس بگیرید. با نوار عمودی، ناحیه‌ی دلخواه را انتخاب کنید و با لمس نماد چشم، عکس اصلی را ببینید. نور و زاویه بر نتیجه اثر دارند. این برآوردها جای تشخیص پزشکی را نمی‌گیرند.</li>
<li><strong>تقویم</strong> — قدم‌های صبح و شب را پس از انجام علامت بزنید. درصد صفحه‌ی خانه میزان پیشرفت برنامه‌ی روزانه را نشان می‌دهد. یادآور هر نوبت را می‌توانید جداگانه روشن کنید.</li>
<li><strong>تاریخچه</strong> — برای مقایسه، دو بررسی را انتخاب کنید. اگر از بررسی قبلی کمتر از سه ساعت گذشته باشد، می‌توانید آن را جایگزین کنید یا هر دو را نگه دارید. با بستن پیام، هر دو بررسی می‌مانند.</li>
</ul>

<h3>حریم خصوصی و راهنمای هوش مصنوعی</h3>

<p>ذخیره‌ی خودکار تاریخچه به‌صورت پیش‌فرض روشن است. اگر ترجیح می‌دهید هر بار خودتان درباره‌ی ذخیره تصمیم بگیرید، این گزینه را در «فضای من» خاموش کنید. عکس‌ها، پروفایل و برنامه‌های مراقبتی روی گوشی می‌مانند. مختصات نقاط چهره در تاریخچه ذخیره نمی‌شود.</p>

<p>از صفحهٔ بررسی، «راهنمای مراقبت» را باز کنید. برای خواندن توضیح هر ناحیه، روی نقطه یا نام آن بزنید. برنامه‌ی صبح و شب و محصولات پیشنهادی از همین صفحه باز می‌شوند. برای دیدن روش استفاده، در تقویم روی نام محصول بزنید. ساخت راهنمای آنلاین با تأیید شما انجام می‌شود. در حالت آنلاین نسخه‌ی کوچک‌شده‌ی عکس و در حالت نیمه‌آنلاین فقط نتیجه‌ی اندازه‌گیری و پاسخ‌های انتخابی ارسال می‌شوند. گزینه‌ی «فعلاً نه» شما را به بررسی آنلاین می‌برد. برای دیدن دوباره‌ی پیام دانلود، «پیشنهاد دانلود مدل‌ها» را در «فضای من» روشن کنید.</p>

</div>

## Releases

[Publish Android release](https://github.com/Jelofen1962/Dermis/actions/workflows/release.yml) publishes each new standard version from a successful Flutter build on `main`. To publish an existing build, select **Run workflow** on `main` and paste the **Flutter build** run ID. The three APKs, AAB and build report must still be available. The workflow attaches them, the verified model archive and `SHA256SUMS` to the version tag at the build commit. Existing releases are left intact. No model export or rebuild is required.

<div dir="rtl" lang="fa">
<p>برای انتشار خروجی موجود، در بخش <bdi>Actions</bdi> گردش کار <bdi>Publish Android release</bdi> را روی شاخه‌ی <bdi>main</bdi> اجرا کنید و شناسه‌ی اجرای موفق <bdi>Flutter build</bdi> را وارد کنید. سه فایل نصب، بسته‌ی اندروید و گزارش ساخت باید هنوز در دسترس باشند. نیازی به ساخت دوباره‌ی برنامه نیست.</p>
</div>

[Technical guide](TECHNICAL.md) · [Design and motion](style.md) · [Scan evaluation](SCAN-AUDIT.md) · [Report an issue](https://github.com/Jelofen1962/Dermis/issues)

## Credits and terms · سازنده و شرایط استفاده

Created by [JelofenTheDev](https://github.com/Jelofen1962). All rights reserved. Private, non-commercial research and evaluation only. Commercial use requires the creator’s permission. [Third-party model notices](TECHNICAL.md#portrait-regions) and font licenses remain applicable.

<p dir="rtl" lang="fa">تمام حقوق برای سازنده‌ی درمیس محفوظ است. این نسخه برای پژوهش و ارزیابی شخصی و غیرتجاری ارائه شده است. استفاده‌ی تجاری نیازمند اجازه‌ی سازنده است. مجوزهای مدل‌ها و قلم‌های به‌کاررفته نیز معتبرند.</p>
