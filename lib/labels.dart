// Keep archived keys and machine-readable exports stable across UI languages.
const _terms={
 'Whole photo':'کل عکس','Left cheek':'گونه‌ی چپ','Right cheek':'گونه‌ی راست','Nose':'بینی','Chin':'چانه','Forehead':'پیشانی',
 'Strong regions':'ناحیه‌های واضح','Measured regions':'ناحیه‌های بررسی‌شده','Combined candidates':'نقاط ترکیبی','Model spot candidates':'نقاط مدل','Uneven lighting flag':'نور نابرابر','Cheek difference (CIE76)':'تفاوت رنگ گونه‌ها',
 'Usable skin':'پوست قابل بررسی','Usable parsed skin':'سهم پوست قابل بررسی','Usable / parsed skin':'سهم قابل بررسی','Skin / window':'پوشش ناحیه','Skin / landmark core':'پوشش مرکز ناحیه','Sampling quality':'کیفیت تصویر','Tone / low red / texture':'یکنواختی رنگ، قرمزی و بافت',
 'Red and dark groups per 10k usable pixels':'تراکم نقاط قرمز و تیره در ده هزار پیکسل','Red and dark groups per 10k':'تراکم نقاط قرمز و تیره','Local tone variation (L*)':'تغییرات روشنایی','Surface contrast (L*)':'تفاوت روشنایی سطح','Color comparison':'مقایسه‌ی رنگ','Within this photo only':'فقط در همین عکس','Missing cheek reference':'گونه‌ها واضح نیستن','Limited by uneven lighting':'نور نامتعادله','Withheld':'داده‌ی کافی نداریم','Unavailable':'در دسترس نیست','Inconclusive':'نامشخص','Strong':'خوب','Limited':'محدود','Good':'خوب',
 'Pigmentation-like area':'ناحیه‌های دارای تغییر رنگ','Blemish pattern':'الگوی نقاط','Wrinkle pattern':'الگوی خطوط','Fewest visible spots':'نقاط بسیار کم','Occasional spots':'نقاط پراکنده','Some spots':'چند نقطه','More spots':'نقاط بیشتر','Most visible spots':'نقاط زیاد','Less like the wrinkle class':'شباهت کمتر به الگوی خطوط','More like the wrinkle class':'شباهت بیشتر به الگوی خطوط','Whole-photo patterns':'الگوهای کلی','Requires three measured regions':'سه ناحیه‌ی واضح لازمه',
 'Color L* / a* / b*':'مختصات رنگ','Spread / tone variation':'پراکندگی و تغییرات رنگ','Dark / shine / shadow':'تیرگی، درخشش و سایه','Irregularity / roughness':'ناهمواری و بافت','Candidate layers':'نشانه‌های هر لایه','Small groups excluded':'نقاط ریز کنار گذاشته‌شده','Pore-like dots / pits':'منافذ و فرورفتگی‌ها','Under-eye darkness':'تیرگی زیر چشم','Dark under-eye area':'سطح تیره‌ی زیر چشم','Under-eye roughness':'بافت زیر چشم','Status':'وضعیت','Insufficient usable skin':'پوست کافی دیده نشد',
 'Tone consistency':'یکنواختی رنگ','Low red contrast':'یکنواختی قرمزی','Texture regularity':'یکنواختی بافت','Consistency index':'یکنواختی','Lightness (L*)':'روشنایی','Red-green (a*)':'قرمز و سبز','Yellow-blue (b*)':'زرد و آبی','Relative redness (a*)':'قرمزی نسبی','Color spread':'پراکندگی رنگ','Tone variation (L*)':'تغییر رنگ','Dark area':'بخش تیره','Irregular texture':'ناهمواری بافت','Roughness (L*)':'بافت سطح','Possible shine':'درخشش احتمالی','Possible shadow':'سایه‌ی احتمالی',
 'Red areas':'قرمزی','Dark spots':'لکه‌های تیره','Line-like marks':'خطوط','Textured areas':'ناحیه‌های بافت‌دار','Highlights':'درخشش','Pore-like dots':'منافذ','Pitted texture':'فرورفتگی‌ها','Pigmentation-like patches':'تغییر رنگ','Dark circle patterns':'تیرگی دور چشم',
 'Upper forehead':'بالای پیشانی','Central forehead':'وسط پیشانی','Left temple':'شقیقه‌ی چپ','Right temple':'شقیقه‌ی راست','Below left eye':'زیر چشم چپ','Below right eye':'زیر چشم راست','Nose bridge':'پل بینی','Nose tip':'نوک بینی','Sides of nose':'کناره‌های بینی','Around mouth':'دور دهان','Jawline':'خط فک',
 'Redness':'قرمزی','Tone variation':'تغییر رنگ','Texture':'بافت','Shine':'درخشش','Reliability':'وضوح','All measured skin':'کل پوست','T-zone':'پیشانی و بینی','U-zone':'گونه‌ها و چانه',
 'eyeDistancePx':'فاصله‌ی چشم‌ها','noseOffsetEyeDistances':'زاویه‌ی صورت','cheekLightnessGap':'اختلاف نور گونه‌ها','laplacianVariance160':'وضوح عکس','meanGray160':'نور عکس',
};
String labelFa(String text){
 final known=_terms[text];
 if(known!=null)return known;
 var value=text.replaceAll(' (count)',' (تعداد)').replaceAll(' (cheek minus under-eye)',' (گونه منهای زیر چشم)').replaceAll(' of 5 measured  /  ',' از ۵ ناحیه • ').replaceAll(' with strong samples',' نمونه‌ی واضح');
 for(final item in _terms.entries){
 value=value.replaceAll(item.key,item.value);
 }
 return value;
}
