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

Dermis helps you compare photos over time and follow a morning and evening routine. It analyzes photos on your phone, works offline and displays dates in the Solar Hijri calendar. The interface is in Persian. The screenshots above use sample data.

### Install

[Download for most Android phones (ARM64)](https://github.com/Jelofen1962/Dermis/releases/latest/download/dermis-release-arm64-v8a.apk) · [All packages and checksums](https://github.com/Jelofen1962/Dermis/releases/latest)

1. Download the APK for your device. Choose `armeabi-v7a` for 32-bit ARM or `x86_64` for an Intel emulator.
2. Open the downloaded APK on Android 9 or newer. The AAB is for distribution tooling.
3. Create your local profile. A photo and an online AI key are both optional.

> **Before updating** — Evaluation builds use temporary signing keys. Android may reject an update signed with a different key. Uninstalling clears local photos, history and plans. Export any reports you need first. PDFs cannot restore the journal.

### Your first week

- **Take a photo** in even light with your face centered. Select an area from the vertical controls or tap the eye to compare with the original. Lighting and camera angle affect the estimates. Dermis does not diagnose skin conditions.
- **Track a routine** by checking off morning and evening steps. The percentage on Home measures steps completed. You can turn on reminders for either period.
- **Compare two scans** in History. If you scan again within three hours, choose whether to replace the previous scan or keep both. Dismissing the prompt keeps both.

### Privacy and optional AI

History auto-save is on by default. Turn it off under **فضای من** to save scans individually. Photo previews, your profile and saved routines stay on the device. Live face coordinates are excluded from history.

For a suggested plan, choose GapGPT in **فضای من ← تنظیمات هوش مصنوعی**. The default model is `gapgpt/deepseek-v4.1-flash`. Choose Gemma or add multiple custom GapGPT model IDs to the saved list. Enable **ذخیره‌ی کلید روی این گوشی** to remember the key across restarts. You can test and save together or save without a network request. Generating a plan requires separate confirmation and sends measurements and optional answers to the provider. Your name and archive stay on the phone. Optional profile details are stored separately in encrypted storage. You can choose to include them in one request, excluding blood type. An independent checkbox sends the original image of the current scan, including any embedded location data, in a gzip-compressed request. Only use this with a compatible vision model. Gzip is lossless transport compression and does not improve image quality. Saved previews are never substituted for the original.

Enable Digikala matches to search in the background for each recommended product. The store receives generic search terms. Results link to live listings and may vary by availability. Check the ingredients before buying. Requests may cost money and the provider may retain submitted data. Encrypted key storage is optional.

<a id="fa"></a>
<div dir="rtl" lang="fa">

<h2>راهنمای فارسی</h2>

<p>با درمیس می‌توانید عکس‌هایتان را در طول زمان مقایسه کنید و برای مراقبت صبح و شب برنامه داشته باشید. بررسی عکس روی گوشی و بدون اینترنت انجام می‌شود. تقویم برنامه شمسی است و تصویرهای بالا با داده‌های نمونه تهیه شده‌اند.</p>

<h3>نصب برنامه</h3>

<p><a href="https://github.com/Jelofen1962/Dermis/releases/latest/download/dermis-release-arm64-v8a.apk">دانلود برای بیشتر گوشی‌های اندرویدی</a> · <a href="https://github.com/Jelofen1962/Dermis/releases/latest">همه‌ی نسخه‌ها و فایل‌های بررسی صحت دانلود</a></p>

<ol>
<li>برای بیشتر گوشی‌ها نسخه‌ی <bdi>ARM64</bdi> مناسب است. برای گوشی‌های ۳۲ بیتی نسخه‌ی <bdi>armeabi-v7a</bdi> را انتخاب کنید.</li>
<li>فایل دانلودشده‌ی <bdi>APK</bdi> را روی اندروید ۹ یا بالاتر باز کنید.</li>
<li>نام خود را وارد کنید. افزودن عکس پروفایل و فعال‌سازی هوش مصنوعی آنلاین اختیاری است.</li>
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

<p>برای دریافت پیشنهاد، در «فضای من» وارد «تنظیمات هوش مصنوعی» شوید و گپ‌جی‌پی‌تی را انتخاب کنید. مدل پیش‌فرض <bdi>gapgpt/deepseek-v4.1-flash</bdi> است. می‌توانید مدل دیگری انتخاب کنید یا شناسه‌ی آن را بنویسید. برای نگهداری کلید پس از بستن برنامه، «ذخیره‌ی کلید روی این گوشی» را روشن کنید. امکان ذخیره با یا بدون آزمایش اتصال وجود دارد. برای ساخت برنامه، تنها پس از تأیید شما اندازه‌گیری‌ها و پاسخ‌های اختیاری ارسال می‌شوند. نام، تاریخچه و گروه خون ارسال نمی‌شوند. برای هر درخواست می‌توانید جداگانه مشخصات پوستی و اصل عکس فعلی را اضافه کنید. اصل عکس می‌تواند اطلاعات مکان داشته باشد. برای ارسال عکس، مدل تصویری با پشتیبانی از درخواست فشرده لازم است. جست‌وجوی دیجی‌کالا اختیاری است و فقط با واژه‌های عمومی محصول انجام می‌شود. ممکن است سرویس هزینه دریافت کند یا اطلاعات ارسالی را نگه دارد. ذخیره‌ی رمزگذاری‌شده‌ی کلید اختیاری است.</p>

</div>

## Releases

[Publish Android release](https://github.com/Jelofen1962/Dermis/actions/workflows/release.yml) publishes each new standard version from a successful Flutter build on `main`. To publish an existing build, select **Run workflow** on `main` and paste the **Flutter build** run ID. The three APKs, AAB and build report must still be available. The workflow attaches them and `SHA256SUMS` to the version tag at the build commit. Existing releases are left intact. No model export or rebuild is required.

<div dir="rtl" lang="fa">
<p>برای انتشار خروجی موجود، در بخش <bdi>Actions</bdi> گردش کار <bdi>Publish Android release</bdi> را روی شاخه‌ی <bdi>main</bdi> اجرا کنید و شناسه‌ی اجرای موفق <bdi>Flutter build</bdi> را وارد کنید. سه فایل نصب، بسته‌ی اندروید و گزارش ساخت باید هنوز در دسترس باشند. نیازی به ساخت دوباره‌ی برنامه نیست.</p>
</div>

[Technical guide](TECHNICAL.md) · [Design and motion](style.md) · [Scan evaluation](SCAN-AUDIT.md) · [Report an issue](https://github.com/Jelofen1962/Dermis/issues)

## Credits and terms · سازنده و شرایط استفاده

Created by [JelofenTheDev](https://github.com/Jelofen1962). All rights reserved. Private, non-commercial research and evaluation only. Commercial use requires the creator’s permission. [Third-party model notices](TECHNICAL.md#portrait-regions) and font licenses remain applicable.

<p dir="rtl" lang="fa">تمام حقوق برای سازنده‌ی درمیس محفوظ است. این نسخه برای پژوهش و ارزیابی شخصی و غیرتجاری ارائه شده است. استفاده‌ی تجاری نیازمند اجازه‌ی سازنده است. مجوزهای مدل‌ها و قلم‌های به‌کاررفته نیز معتبرند.</p>
