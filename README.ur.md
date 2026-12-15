# Termi

[English](README.md) · **اردو** · [简体中文](README.zh-CN.md) · [Español](README.es.md) · [日本語](README.ja.md)

<div dir="rtl">

macOS کے لیے ایک صاف ستھرا، سادہ ٹرمینل: Zig میں لکھا گیا تیز ٹرمینل انجن، اور اس پر Swift کا نیٹو انٹرفیس۔

Apple Silicon پر macOS 26 یا اس سے نیا ورژن درکار ہے۔

## خصوصیات

- **ٹیب جو بتاتے ہیں کہ وہ کیا کر رہے ہیں۔** کسی ٹیب کے رائٹ کلک مینو سے اسے رنگ دیں، تو اس کا عنوان اور اس کے دائیں سرے پر ایک نقطہ اسی رنگ کے ہو جاتے ہیں۔ گھومتا نشان بتاتا ہے کہ کوئی کمانڈ چل رہی ہے، کہربائی نقطہ کہ گھنٹی بجی، اور سرخ نشان کہ پچھلی کمانڈ ناکام ہوئی۔
- **ہر ٹرمینل کے نیچے ایک بار۔** فائل منسلک کریں (اس کا پاتھ پرامپٹ میں لکھ دیا جاتا ہے)، git برانچ دیکھیں (غیر محفوظ تبدیلیوں پر ایک نقطے کے ساتھ)، اور یہ کہ پچھلی کمانڈ کیسے ختم ہوئی اور کتنی دیر لگی۔
- **سیٹنگز کی ونڈو۔** System Settings کے انداز کے صفحات، تلاش کے ساتھ، جو `settings.json` کو اسی جگہ بدلتے ہیں اور آپ کے تبصرے برقرار رکھتے ہیں۔
- **42 تھیمز۔** Themes کے صفحے پر پیش نظارہ کارڈز، اور تھیم سسٹم کی لائٹ اور ڈارک ظاہری شکل کے ساتھ بدل سکتی ہے۔
- **Markdown ویور۔** کسی Markdown فائل کے پاتھ پر Cmd دبا کر کلک کریں تو وہ ٹرمینل کے ساتھ رینڈر ہو کر کھل جاتی ہے۔ فائل بدلنے پر یہ خود دوبارہ لوڈ ہو جاتی ہے۔
- **ایپ کے اندر اپ ڈیٹس۔** ریلیز بلڈز نئے ورژن دیکھتی ہیں اور نیچے والے بار میں ان کی پیشکش کرتی ہیں۔
- **zsh میں ہسٹری کی تجاویز اور fzf۔** ٹائپ کرتے وقت آپ کی ہسٹری سے ہلکی سی تجویز، اور Ctrl+R، Ctrl+T اور Alt+C پر fzf کی فہرستیں۔ دونوں Termi کے ساتھ آتے ہیں، ہر ایک کا Settings میں اپنا سوئچ ہے، اور اگر آپ کا اپنا سیٹ اپ انہیں لوڈ کرتا ہے تو یہ ہٹ جاتے ہیں۔

</div>

![سرگرمی کے نشانات والے رنگین ٹیب](docs/screenshots/tabs.png)

![سیٹنگز کی ونڈو](docs/screenshots/settings.png)

![تھیمز کا صفحہ](docs/screenshots/themes.png)

<div dir="rtl">

## انسٹال کرنا

[تازہ ترین ریلیز](https://github.com/Faran52/termi/releases/latest) سے `Termi-<version>.dmg` ڈاؤن لوڈ کریں، اسے کھولیں اور Termi کو Applications پر ڈریگ کریں۔

بلڈز ابھی notarize نہیں ہوئیں، اس لیے macOS پہلی بار کھولنے سے روکتا ہے۔ ایک بار Termi کھولیں، پھر System Settings > Privacy & Security میں جا کر Open Anyway منتخب کریں۔ بعد کی اپ ڈیٹس ایپ کے اندر سے انسٹال ہوتی ہیں۔

## کنفیگریشن

سیٹنگز `~/Library/Application Support/com.faran52.termi/settings.json` میں ہوتی ہیں۔ یہ تبصروں (`//`، `/* */`) اور آخری کوموں والا JSON ہے۔ اس کے ساتھ ایک JSON Schema لکھا جاتا ہے، تاکہ VS Code جیسے ایڈیٹر ہر key مکمل اور چیک کر سکیں۔ سیٹنگز کی ونڈو (Termi > Settings…، یا Cmd-,) اسی فائل میں تبدیلی کرتی ہے۔

اپنی تھیمز `settings.json` کے ساتھ والے `themes` فولڈر میں رکھیں۔

## بلڈ کرنا

Xcode (Metal Toolchain کے ساتھ)، Zig 0.17 اور gettext درکار ہیں۔

</div>

```sh
zig build                                  # debug build: zig-out/Termi.app
zig build -Doptimize=ReleaseFast           # release build
zig build test                             # Zig and Xcode unit tests, lint and format checks
```

<div dir="rtl">

## لائسنس

MIT۔ دیکھیں [LICENSE](LICENSE)۔

تھرڈ پارٹی کوڈ اور ان کے لائسنس: [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)۔

</div>
