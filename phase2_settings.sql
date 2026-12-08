-- মাদ্রাসার আসল তথ্য বসানোর SQL
update public.app_settings
set value = value || jsonb_build_object(
  'name_en', 'Hajipur Noore Madina Madrasah & Orphanage',
  'phone', '01766499011',
  'address_bn', 'হাজীপুর (দক্ষিণপাড়া), পাক হাজীপুর, লাউর ফতেপুর, নবীনগর, ব্রাহ্মণবাড়িয়া',
  'address_en', 'Hajipur (Dakshinpara), Pak Hajipur, Laur Fatehpur, Nabinagar, Brahmanbaria',
  'history', 'এলাকার ধর্মপ্রাণ মানুষ ও শিক্ষানুরাগী ব্যক্তিবর্গের প্রচেষ্টায় ০১-০৩-২০২১ ইং তারিখে একটি ছোট কক্ষে ও মসজিদ সংলগ্ন স্থানে কয়েকজন শিক্ষার্থী নিয়ে যাত্রা শুরু হয়। স্থানীয় মুরব্বি, দাতা সদস্য ও শিক্ষকদের সহযোগিতায় প্রতিষ্ঠানটি আজ একটি পূর্ণাঙ্গ ও সুশৃঙ্খল দ্বীনি শিক্ষা প্রতিষ্ঠানে রূপ নিয়েছে।',
  'mission', jsonb_build_array(
    'কুরআন ও সুন্নাহর বিশুদ্ধ শিক্ষা প্রচার।',
    'দ্বীনি ও আধুনিক শিক্ষার সমন্বয়।',
    'আদর্শ, সৎ ও নৈতিক চরিত্রবান নাগরিক তৈরি।'),
  'education', 'কুরআন মাজিদ শিক্ষা, হিফজ, বাংলা ও ইংরেজি শিক্ষা, আদব-আখলাক, জানাযা, জুমা ও ঈদের নামাজ এবং প্রয়োজনীয় দোয়া-কালাম ও মাসলা-মাসায়েল হাতে-কলমে শিক্ষা দেওয়া হয়।',
  'students', 45,
  'teachers', jsonb_build_array(
    jsonb_build_object('name','হাফেজ মাওঃ কাওছার আহমদ','role','মুহতামিম (পরিচালক)'),
    jsonb_build_object('name','হাফেজ সিবগাতুল্লাহ','role','প্রধান শিক্ষক'),
    jsonb_build_object('name','মাওঃ হাবিবুল্লাহ','role','নূরানী শিক্ষক'),
    jsonb_build_object('name','মাওঃ আব্দুল হাফিজ','role','সহকারী শিক্ষক'))
)
where key = 'madrasa';
select value->>'name_en' as name_en, value->>'phone' as phone from public.app_settings where key='madrasa';
