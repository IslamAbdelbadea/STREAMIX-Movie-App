import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LocalizationService {
  static final LocalizationService _instance = LocalizationService._internal();

  factory LocalizationService() {
    return _instance;
  }

  LocalizationService._internal();

  Locale _currentLocale = const Locale('en');

  /// Always available: screens register a listener in initState, which can run
  /// before init() has finished reading the saved language.
  final ValueNotifier<Locale> _localeNotifier = ValueNotifier<Locale>(const Locale('en'));

  /// Initialize localization service and load saved locale (if any)
  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lang = prefs.getString('app_locale') ?? _currentLocale.languageCode;
      _currentLocale = Locale(lang);
      _localeNotifier.value = _currentLocale;
    } catch (_) {}
  }

  Locale get currentLocale => _currentLocale;

  ValueNotifier<Locale> get localeNotifier => _localeNotifier;

  bool get isArabic => _currentLocale.languageCode == 'ar';

  void setLocale(Locale locale) {
    _currentLocale = locale;
    _localeNotifier.value = locale;

    // The response cache is keyed by URL, and the URL carries the language, so
    // each language keeps its own entries. Wiping it here threw away the other
    // language every time and made switching back slow and half-painted.

    // Persist the selected language (fire-and-forget, non-blocking)
    try {
      SharedPreferences.getInstance()
          .then((prefs) => prefs.setString('app_locale', locale.languageCode))
          .ignore();
    } catch (_) {}
  }

  // Translation map: English and Arabic strings
  static const Map<String, Map<String, String>> translations = {
    'acting': {'en': 'Acting', 'ar': 'تمثيل'},
    'directing': {'en': 'Directing', 'ar': 'إخراج'},
    'writing': {'en': 'Writing', 'ar': 'كتابة'},
    'production': {'en': 'Production', 'ar': 'إنتاج'},
    'crew': {'en': 'Behind the camera', 'ar': 'خلف الكاميرا'},
    'sort_newest': {'en': 'Newest', 'ar': 'الأحدث'},
    'sort_rating': {'en': 'Top rated', 'ar': 'الأعلى تقييمًا'},
    'sort_popular': {'en': 'Most popular', 'ar': 'الأشهر'},
    'sort_by': {'en': 'Sort', 'ar': 'الترتيب'},
    'filter_all': {'en': 'All', 'ar': 'الكل'},
    'filter_tv': {'en': 'TV programmes', 'ar': 'برامج تلفزيونية'},
    'self': {'en': 'Self', 'ar': 'بنفسه'},
    'self_group': {'en': 'As themselves', 'ar': 'ظهور بنفسه'},
    'animation': {'en': 'Animation', 'ar': 'أنيميشن'},
    'job_director': {'en': 'Director', 'ar': 'مخرج'},
    'job_writer': {'en': 'Writer', 'ar': 'كاتب'},
    'job_producer': {'en': 'Producer', 'ar': 'منتج'},
    'job_exec_producer': {'en': 'Executive producer', 'ar': 'منتج منفذ'},
    'job_dop': {'en': 'Cinematographer', 'ar': 'مدير تصوير'},
    'job_editor': {'en': 'Editor', 'ar': 'مونتير'},
    'job_music': {'en': 'Composer', 'ar': 'موسيقى تصويرية'},
    'job_novel': {'en': 'Novel', 'ar': 'رواية'},

    'people': {'en': 'People', 'ar': 'أشخاص'},
    'plays': {'en': 'Plays', 'ar': 'مسرحيات'},
    'plays_note': {
      'en': 'TMDb has no theatre category. These are plays it lists as films under their Arabic title, so a search finds the rest by name.',
      'ar': 'لا يصنّف TMDb المسرحيات كقسم مستقل. هذه مسرحيات مدرجة كأفلام بعنوانها العربي، والبحث يعثر على الباقي بالاسم.',
    },
    'known_plays': {'en': 'Well known plays', 'ar': 'مسرحيات معروفة'},
    'search_plays': {'en': 'Search plays', 'ar': 'ابحث عن مسرحية'},
    'films': {'en': 'Films', 'ar': 'أفلام'},
    'series': {'en': 'Series', 'ar': 'مسلسلات'},
    'anime': {'en': 'Anime', 'ar': 'أنمي'},
    'cartoons': {'en': 'Cartoons', 'ar': 'كرتون'},
    'recent_searches': {'en': 'Recent searches', 'ar': 'آخر ما بحثت عنه'},
    'clear_all': {'en': 'Clear all', 'ar': 'مسح الكل'},
    'clear_search_history_confirm': {'en': 'Delete every saved search?', 'ar': 'تحذف كل عمليات البحث المحفوظة؟'},
    'filter_browse_note': {'en': 'TMDb cannot search inside a genre, so this tab shows the most popular titles in it. Type to search by name.', 'ar': 'TMDb مش بيدعم البحث بالاسم جوه نوع معين، فالتاب ده بيعرض أشهر الأعمال فيه. اكتب للبحث بالاسم.'},
    'search_by_name_hint': {'en': 'Search films, series, anime and cartoons by name', 'ar': 'دوّر على أفلام ومسلسلات وأنمي وكرتون بالاسم'},
    'availability_by_justwatch': {'en': 'Availability data by JustWatch', 'ar': 'بيانات التوفر من JustWatch'},
    'link_copied': {'en': 'Link copied', 'ar': 'اللينك اتنسخ'},
    'err_generic': {'en': 'Something went wrong. Try again.', 'ar': 'حصلت مشكلة. حاول تاني.'},
    'err_no_key': {'en': 'No TMDb API key is configured.', 'ar': 'مفيش مفتاح TMDb متظبط.'},
    'err_api_key': {'en': 'TMDb rejected the API key.', 'ar': 'TMDb رفض مفتاح الـAPI.'},
    'err_not_found': {'en': 'That title could not be found.', 'ar': 'العنوان ده مش موجود.'},
    'err_rate_limited': {'en': 'TMDb is rate limiting requests. Try again in a moment.', 'ar': 'TMDb بيحدد الطلبات دلوقتي. حاول تاني بعد شوية.'},
    'err_server': {'en': 'TMDb is having trouble right now.', 'ar': 'في مشكلة في TMDb دلوقتي.'},
    'err_timeout': {'en': 'The request timed out. Check your connection.', 'ar': 'الطلب خد وقت طويل. اتأكد من النت.'},
    'err_offline': {'en': 'No connection. Check your network and try again.', 'ar': 'مفيش اتصال. اتأكد من النت وحاول تاني.'},
    'err_no_internet': {'en': 'No internet connection. Check your network and try again.', 'ar': 'مفيش اتصال بالنت. اتأكد من الشبكة وحاول تاني.'},
    'wrong_password': {'en': 'The password is incorrect.', 'ar': 'كلمة المرور مش صحيحة.'},
    'err_bad_data': {'en': 'TMDb sent data the app could not read.', 'ar': 'TMDb بعت بيانات التطبيق مش قادر يقراها.'},
    'trailer': {'en': 'Trailer', 'ar': 'الإعلان'},
    'onboard_1_title': {'en': 'Every film, one place.', 'ar': 'كل الأفلام في مكان واحد'},
    'onboard_1_body': {
      'en': 'Thousands of films and series with their details in one app.',
      'ar': 'آلاف الأفلام والمسلسلات بتفاصيلها في تطبيق واحد.'
    },
    'onboard_2_title': {'en': 'Find something for tonight.', 'ar': 'لاقي حاجة تتفرج عليها الليلة'},
    'onboard_2_body': {
      'en': 'Browse by genre, or see what is popular right now.',
      'ar': 'اتصفح حسب النوع، أو شوف الأشهر دلوقتي.'
    },
    'onboard_3_title': {'en': 'Know before you commit.', 'ar': 'اعرف قبل ما تختار'},
    'onboard_3_body': {
      'en': 'Cast, runtime, rating and the trailer before you pick.',
      'ar': 'الممثلين، المدة، التقييم، والإعلان قبل ما تقرر.'
    },
    'onboard_4_title': {'en': 'Start without an account.', 'ar': 'ابدأ من غير حساب'},
    'onboard_4_body': {
      'en': 'Browse as a guest, and sign in only when you need it.',
      'ar': 'اتصفح كضيف، وسجّل دخول بس لما تحتاج.'
    },
    'onboard_5_title': {'en': 'Your list follows you.', 'ar': 'قايمتك معاك في كل مكان'},
    'onboard_5_body': {
      'en': 'Watchlist, favourites and history on any device.',
      'ar': 'المفضلة والسجل على أي جهاز.'
    },
    'votes_count': {'en': '%n votes', 'ar': '%n تصويت'},
    'where_to_watch': {'en': 'Where to watch', 'ar': 'يتشاف فين'},
    'collapse_menu': {'en': 'Collapse menu', 'ar': 'اطوِ القائمة'},
    'expand_menu': {'en': 'Expand menu', 'ar': 'وسّع القائمة'},
    'included': {'en': 'Included', 'ar': 'ضمن الاشتراك'},
    'free': {'en': 'Free', 'ar': 'مجاني'},
    'with_ads': {'en': 'With ads', 'ar': 'بإعلانات'},
    'rent': {'en': 'Rent', 'ar': 'إيجار'},
    'buy': {'en': 'Buy', 'ar': 'شراء'},
    'image_unavailable': {'en': 'This image could not be loaded.', 'ar': 'الصورة دي مش راضية تتحمّل.'},
    'select_all': {'en': 'Select all', 'ar': 'اختر الكل'},
    'deselect_all': {'en': 'Deselect all', 'ar': 'إلغاء الاختيار'},
    'selected_count': {'en': '%n selected', 'ar': 'مختار: %n'},
    'removed_count': {'en': 'Removed %n', 'ar': 'اتشال %n'},
    'undo': {'en': 'Undo', 'ar': 'رجّع'},
    'providers_empty': {
      'en': 'Not streaming in Egypt right now.',
      'ar': 'مش متاح على منصات في مصر دلوقتي.'
    },
    'providers_failed': {
      'en': 'Could not check where to watch.',
      'ar': 'معرفناش نتأكد من منصات المشاهدة.'
    },
    'no_provider_link': {'en': 'No link is available for this provider yet.', 'ar': 'مفيش لينك متاح للمزوّد ده لسه.'},
    'close': {'en': 'Close', 'ar': 'إغلاق'},
    'select_avatar': {'en': 'Select avatar', 'ar': 'اختار الصورة'},
    'browsing_as_guest': {'en': 'Browsing without an account', 'ar': 'بتتفرج من غير حساب'},
    'trending': {'en': 'Trending', 'ar': 'الرائج'},
    'recommended_for_you': {'en': 'Recommended for you', 'ar': 'مقترح ليك'},
    'from_your_ratings': {'en': 'From your ratings', 'ar': 'من تقييماتك'},
    'close_to_your_likes': {'en': 'Close to what you liked', 'ar': 'قريب من اللي عجبك'},
    'from_your_model': {'en': 'From your model', 'ar': 'من الموديل بتاعك'},
    'rate_n_stars': {'en': 'Rate %n stars', 'ar': 'قيّم %n نجوم'},
    'please_enter_your_phone': {
      'en': 'Please enter your phone number',
      'ar': 'من فضلك اكتب رقم تليفونك'
    },
    'rate_it': {'en': 'Rate it', 'ar': 'قيّمه'},
    'your_rating': {'en': 'Your rating', 'ar': 'تقييمك'},
    'because_you_liked': {'en': 'Because you liked', 'ar': 'لأنك حبيت'},
    'watchlist_empty': {'en': 'Your watchlist is empty. Tap the bookmark on any film.', 'ar': 'قائمة المشاهدة فاضية. دوس على العلامة في أي فيلم.'},
    'favorites_empty': {'en': 'No favourites yet. Tap the heart on a film you love.', 'ar': 'مفيش مفضلة لسه. دوس على القلب في أي فيلم عجبك.'},
    'history_empty': {'en': 'Films you open will show up here.', 'ar': 'الأفلام اللي هتفتحها هتظهر هنا.'},
    'results_of': {'en': 'results', 'ar': 'نتيجة'},
    'about_body': {'en': 'Streamix helps you decide what to watch: browse by genre, search any title, keep a watchlist that follows you between devices, and see everything about a film before you start it.', 'ar': 'Streamix بيساعدك تقرر تتفرج على إيه: اتصفح بالنوع، دوّر على أي عنوان، احتفظ بقائمة مشاهدة بتتبعك على أجهزتك، وشوف كل حاجة عن الفيلم قبل ما تبدأه.'},
    'about_data': {'en': 'All movie information, posters and artwork are supplied by The Movie Database (TMDb). Streamix stores none of it and shows the credit TMDb asks for wherever their data appears.', 'ar': 'كل معلومات الأفلام والبوسترات والصور مقدمة من The Movie Database (TMDb). Streamix مش بيخزنها وبيحط الكريدت اللي TMDb بيطلبه في كل مكان بتظهر فيه بياناتهم.'},
    'about_where_data': {'en': 'Where the data comes from', 'ar': 'البيانات جاية منين'},
    'trailer_unavailable': {
      'en': 'This trailer cannot be played inside the app.',
      'ar': 'الإعلان ده مش بيشتغل جوه التطبيق.'
    },
    'watch_on_youtube': {'en': 'Watch on YouTube', 'ar': 'شوفه على يوتيوب'},
    'about_credits': {'en': 'Credits and licences', 'ar': 'الكريدت والتراخيص'},
    'about_credits_body': {
      'en': 'The app code is MIT licensed. The recommender model inside the app is not: it is built from the MovieLens 32M dataset and carries the terms of that dataset.',
      'ar': 'كود التطبيق مرخّص بـ MIT. أما موديل الترشيحات اللي جوه التطبيق فمش كده: هو مبني على بيانات MovieLens 32M وبيمشي بشروط الرخصة بتاعة البيانات دي.'
    },
    'about_ml_title': {
      'en': 'MovieLens 32M, GroupLens Research',
      'ar': 'مجموعة أبحاث GroupLens (MovieLens 32M)'
    },
    'about_ml_body': {
      'en': 'Recommendations use a model derived from the MovieLens 32M dataset, published by GroupLens Research at the University of Minnesota. It is used and redistributed under the GroupLens usage licence, which is published at files.grouplens.org/datasets/movielens/ml-32m-README.html. GroupLens and the University of Minnesota do not endorse this app.',
      'ar': 'الترشيحات بتستخدم موديل مبني على بيانات MovieLens 32M اللي بتنشرها مجموعة أبحاث GroupLens في جامعة مينيسوتا. بنستخدمه وبنعيد توزيعه تحت رخصة استخدام GroupLens المنشورة على files.grouplens.org/datasets/movielens/ml-32m-README.html. GroupLens وجامعة مينيسوتا مش بيدعموا التطبيق ده ولا بيأيدوه.'
    },
    'about_ml_citation': {
      'en': 'F. Maxwell Harper and Joseph A. Konstan. 2015. The MovieLens Datasets: History and Context. ACM Transactions on Interactive Intelligent Systems 5, 4: 19:1-19:19. https://doi.org/10.1145/2827872',
      'ar': 'F. Maxwell Harper and Joseph A. Konstan. 2015. The MovieLens Datasets: History and Context. ACM Transactions on Interactive Intelligent Systems 5, 4: 19:1-19:19. https://doi.org/10.1145/2827872'
    },
    'about_justwatch': {
      'en': 'Streaming availability comes from JustWatch, through TMDb.',
      'ar': 'بيانات توفر المشاهدة جاية من JustWatch عن طريق TMDb.'
    },
    'about_footer': {'en': 'Built with Flutter. Streamix is an independent project and is not affiliated with TMDb.', 'ar': 'مبني بـ Flutter. Streamix مشروع مستقل ومش تابع لـ TMDb.'},
    'version': {'en': 'Version', 'ar': 'الإصدار'},
    'skip': {'en': 'Skip', 'ar': 'تخطي'},
    'next': {'en': 'Next', 'ar': 'التالي'},
    'get_started': {'en': 'Get started', 'ar': 'يلا نبدأ'},
    'browse_as_guest': {'en': 'Browse without an account', 'ar': 'اتفرج من غير حساب'},
    'continue_as_guest': {'en': 'Continue as guest', 'ar': 'كمّل كزائر'},
    'search_people_prompt': {
      'en': 'Search for an actor, a director or anyone in the credits.',
      'ar': 'دوّر على ممثل أو مخرج أو أي حد في فريق العمل.',
    },
    'search_prompt': {
      'en': 'Search for a film, a series, anime or a person.',
      'ar': 'دوّر على فيلم أو مسلسل أو أنمي أو شخص.',
    },
    'add_profile_photo': {'en': 'Add a profile photo', 'ar': 'ضيف صورة للبروفايل'},
    'choose_from_gallery': {'en': 'Choose a photo from the gallery', 'ar': 'اختار صورة من المعرض'},
    'remove_photo': {'en': 'Remove the photo', 'ar': 'شيل الصورة'},
    'continue_with_google': {'en': 'Continue with Google', 'ar': 'كمّل بحساب جوجل'},
    'google_failed': {
      'en': 'Google could not sign you in. Check your connection and try again.',
      'ar': 'جوجل مش عارف يسجّل دخولك. اتأكد من الاتصال وجرّب تاني.',
    },
    'photo_not_changed': {'en': 'No photo was picked, so the avatar stays as it was.', 'ar': 'مفيش صورة اتاختارت، فالصورة زي ما هي.'},
    'accounts_unavailable': {
      'en': 'Accounts are unavailable right now. You can browse as a guest.',
      'ar': 'الحسابات مش متاحة دلوقتي. تقدر تتفرج كزائر.',
    },
    'guest': {'en': 'Guest', 'ar': 'زائر'},
    'retry': {'en': 'Try again', 'ar': 'حاول تاني'},
    'seasons': {'en': 'Seasons', 'ar': 'المواسم'},
    'episodes': {'en': 'Episodes', 'ar': 'الحلقات'},
    'no_episodes': {'en': 'No episodes listed', 'ar': 'لا توجد حلقات مدرجة'},
    'from_same_collection': {'en': 'From the same collection', 'ar': 'من نفس المجموعة'},
    'could_not_load': {'en': 'That did not load. Try again.', 'ar': 'ما حصلش تحميل. حاول تاني.'},
    'about': {'en': 'About Streamix', 'ar': 'عن Streamix'},
    'watch_trailer': {'en': 'Watch trailer', 'ar': 'شوف الإعلان'},
    'no_trailer': {'en': 'No trailer available', 'ar': 'مفيش إعلان متاح'},
    'appTitle': {'en': 'Movie App', 'ar': 'تطبيق الأفلام'},
    'home': {'en': 'Home', 'ar': 'الرئيسية'},
    'browse': {'en': 'Browse', 'ar': 'استعرض'},
    'search': {'en': 'Search', 'ar': 'بحث'},
    'profile': {'en': 'Profile', 'ar': 'الملف الشخصي'},
    'settings': {'en': 'Settings', 'ar': 'الإعدادات'},
    'chatbot': {'en': 'Chatbot', 'ar': 'روبوت الدردشة'},
    'seeMore': {'en': 'See More', 'ar': 'عرض المزيد'},
    'recommendations': {'en': 'Recommendations', 'ar': 'التوصيات'},
    'genreRecommend': {
      'en': 'Recommend an action movie',
      'ar': 'أوصِ بفيلم أكشن'
    },
    'similarMovie': {
      'en': 'Movies like Inception',
      'ar': 'أفلام مثل Inception'
    },
    'noRecommendations': {
      'en': 'No recommendations available',
      'ar': 'لا توصيات متاحة'
    },
    'login': {'en': 'Login', 'ar': 'دخول'},
    'logout': {'en': 'Logout', 'ar': 'تسجيل الخروج'},
    'sign_out_failed': {
      'en': 'Could not sign out. Check your connection and try again.',
      'ar': 'ما قدرناش نسجّل الخروج. اتأكد من الاتصال وحاول تاني.'
    },
    'forgotPassword': {'en': 'Forgot Password', 'ar': 'هل نسيت كلمة المرور؟'},
    'email': {'en': 'Email', 'ar': 'البريد الإلكتروني'},
    'password': {'en': 'Password', 'ar': 'كلمة المرور'},
    'confirmPassword': {'en': 'Confirm Password', 'ar': 'تأكيد كلمة المرور'},
    'language': {'en': 'Language', 'ar': 'اللغة'},
    'theme': {'en': 'Theme', 'ar': 'المظهر'},
    'back': {'en': 'Back', 'ar': 'رجوع'},
    'press_back_again_to_exit': {
      'en': 'Press back again to exit',
      'ar': 'دوس رجوع تاني للخروج',
    },
    'sign_in_subtitle': {
      'en': 'Sign in to keep your library with you.',
      'ar': 'سجّل الدخول لتبقى مكتبتك معك.'
    },
    'create_account_subtitle': {
      'en': 'One account, and your library follows you.',
      'ar': 'حساب واحد، ومكتبتك تبقى معك.'
    },
    'poster_layout': {'en': 'Poster layout', 'ar': 'شكل البوسترات'},
    'sensitive_content': {'en': 'Hide sensitive content', 'ar': 'إخفاء المحتوى الحساس'},
    'hidden_by_filter': {
      'en': 'Hidden by your content filter',
      'ar': 'مخفي بسبب فلتر المحتوى',
    },
    'hidden_by_filter_note': {
      'en': 'You can turn the filter off in Settings.',
      'ar': 'تقدر توقف الفلتر من الإعدادات.',
    },
    'sensitive_content_note': {
      'en': 'Hides sexual and sexual-violent titles from search, browse and every row.',
      'ar': 'يخفي الأعمال الجنسية والعنيفة جنسيًا من البحث والاستعراض وكل الصفوف.',
    },
    'view_grid': {'en': 'Grid', 'ar': 'مربعات'},
    'view_list': {'en': 'List', 'ar': 'قائمة'},
    'show_as_list': {'en': 'Show as list', 'ar': 'اعرض كقائمة'},
    'show_as_grid': {'en': 'Show as grid', 'ar': 'اعرض كمربعات'},
    'darkMode': {'en': 'Dark Mode', 'ar': 'الوضع الداكن'},
    'lightMode': {'en': 'Light Mode', 'ar': 'الوضع الفاتح'},
    'downloadedMovies': {'en': 'Downloaded Movies', 'ar': 'الأفلام المحملة'},
    'genre': {'en': 'Genre', 'ar': 'النوع'},
    'year': {'en': 'Year', 'ar': 'السنة'},
    'rating': {'en': 'Rating', 'ar': 'التقييم'},
    'description': {'en': 'Description', 'ar': 'الوصف'},
    'cast': {'en': 'Cast', 'ar': 'الممثلون'},
    'keywords': {'en': 'Keywords', 'ar': 'كلمات مفتاحية'},
    'categories': {'en': 'Categories', 'ar': 'تصنيفات'},
    'directors': {'en': 'Directors', 'ar': 'المخرجون'},
    'watch': {'en': 'Watch', 'ar': 'مشاهدة'},
    'sign_in': {'en': 'Sign In', 'ar': 'تسجيل الدخول'},
    'sign_in_with_google': {
      'en': 'Sign in with Google',
      'ar': 'تسجيل الدخول بواسطة جوجل'
    },
    'or': {'en': 'OR', 'ar': 'أو'},
    'dont_have_account': {
      'en': "Don't have an account?",
      'ar': 'لا تملك حساب؟'
    },
    'have_account': {'en': 'Do you have an account?', 'ar': 'هل لديك حساب؟'},
    'create_account': {'en': 'Create account', 'ar': 'إنشاء حساب'},
    'name': {'en': 'Name', 'ar': 'الاسم'},
    'avatar': {'en': 'Avatar', 'ar': 'الصورة الرمزية'},
    'phone_number': {'en': 'Phone Number', 'ar': 'رقم الهاتف'},
    'please_enter_your_name': {
      'en': 'Please enter your name',
      'ar': 'يرجى إدخال اسمك'
    },
    'please_enter_your_email': {
      'en': 'Please enter your email',
      'ar': 'يرجى إدخال بريدك الإلكتروني'
    },
    'please_enter_password': {
      'en': 'Please enter a password',
      'ar': 'يرجى إدخال كلمة المرور'
    },
    'please_confirm_password': {
      'en': 'Please confirm your password',
      'ar': 'يرجى تأكيد كلمة المرور'
    },
    'invalid_phone': {
      'en': 'Please enter a valid phone number',
      'ar': 'يرجى إدخال رقم هاتف صالح'
    },
    'registration_successful': {
      'en': 'Registration successful! Redirecting to login',
      'ar': 'تم التسجيل بنجاح! جارٍ التحويل إلى صفحة الدخول'
    },
    'email_verification_link_sent': {
      'en': 'Verification link sent to your email. Please check your email.',
      'ar': 'تم إرسال رابط التحقق إلى بريدك الإلكتروني. يرجى فحص بريدك.'
    },
    'please_verify_email_before_login': {
      'en': 'Please verify your email before logging in',
      'ar': 'يرجى التحقق من بريدك الإلكتروني قبل تسجيل الدخول'
    },
    'registration_successful_but_email_issue': {
      'en':
          'Registration successful, but there was an issue sending verification email. Please proceed to login.',
      'ar':
          'تم التسجيل بنجاح، لكن حدثت مشكلة في إرسال البريد الإلكتروني. يرجى المتابعة لتسجيل الدخول.'
    },
    'failed_save_server': {
      'en': 'Failed to save user data to server, continuing locally',
      'ar': 'فشل حفظ بيانات المستخدم على الخادم، سيتم الحفظ محلياً'
    },
    'enter_your_email': {
      'en': 'Enter your email',
      'ar': 'أدخل بريدك الإلكتروني'
    },
    'enter_your_password': {
      'en': 'Enter your password',
      'ar': 'أدخل كلمة المرور'
    },
    'password_min_length': {
      'en': 'Password must be at least 6 characters',
      'ar': 'يجب أن تكون كلمة المرور 6 أحرف على الأقل'
    },
    'google_unavailable': {
      'en': 'Google sign-in is not set up in this build yet. Use your email, or continue as a guest.',
      'ar': 'تسجيل الدخول بجوجل مش متظبط في النسخة دي لسه. استخدم بريدك، أو كمّل كزائر.'
    },
    'add_to_watchlist': {
      'en': 'Add to Watchlist',
      'ar': 'إضافة إلى قائمة المشاهدة'
    },
    'remove_from_watchlist': {
      'en': 'Remove from Watchlist',
      'ar': 'إزالة من قائمة المشاهدة'
    },
    'add_to_favorites': {'en': 'Add to Favorites', 'ar': 'إضافة إلى المفضلة'},
    'remove_from_favorites': {
      'en': 'Remove from Favorites',
      'ar': 'إزالة من المفضلة'
    },
    'favorites': {'en': 'Favorites', 'ar': 'المفضلة'},
    'screenshots': {'en': 'Screenshots', 'ar': 'لقطات شاشة'},
    // One row, one name, on films and on series alike: TMDb's similar list
    // holds titles of the same kind as the page it came from, so calling it
    // "Similar Movies" was wrong on every series page.
    'similar_titles': {'en': 'Similar', 'ar': 'مشابه'},
    'summary': {'en': 'Summary', 'ar': 'الملخص'},
    'available_now': {'en': 'Available Now', 'ar': 'متوفر الآن'},
    'watch_now': {'en': 'Watch Now', 'ar': 'شاهد الآن'},
    'see_more': {'en': 'See More', 'ar': 'عرض المزيد'},
    'edit_profile': {'en': 'Edit Profile', 'ar': 'تعديل الملف'},
    'exit': {'en': 'Exit', 'ar': 'خروج'},
    'watch_list': {'en': 'Watch List', 'ar': 'قائمة المشاهدة'},
    'history': {'en': 'History', 'ar': 'السجل'},
    'search_hint': {'en': 'Search', 'ar': 'ابحث'},
    'movie_recommendation_bot': {
      'en': 'Movie Recommendation Bot 🎥',
      'ar': 'روبوت توصية الأفلام 🎥'
    },
    'type_or_press_mic': {
      'en': 'Type or press the mic...',
      'ar': 'اكتب أو اضغط الميكروفون...'
    },
    'new_conversation': {'en': 'New Conversation', 'ar': 'محادثة جديدة'},
    'cancel': {'en': 'Cancel', 'ar': 'إلغاء'},
    'yes': {'en': 'Yes', 'ar': 'نعم'},
    'genres': {'en': 'Genres', 'ar': 'الأنواع'},
    'delete_account': {'en': 'Delete Account', 'ar': 'حذف الحساب'},
    'delete_account_confirmation': {
      'en':
          'Are you sure you want to permanently delete your account? This action cannot be undone.',
      'ar':
          'هل أنت متأكد أنك تريد حذف حسابك نهائياً؟ هذا الإجراء لا يمكن التراجع عنه.'
    },
    'account_deleted': {
      'en': 'Account deleted successfully',
      'ar': 'تم حذف الحساب بنجاح'
    },
    'account_delete_error': {
      'en': 'Error deleting account',
      'ar': 'خطأ أثناء حذف الحساب'
    },
    'reenter_password': {
      'en': 'Re-enter Password',
      'ar': 'أعد إدخال كلمة المرور'
    },
    'reauth_failed': {
      'en': 'Re-authentication failed',
      'ar': 'فشل إعادة المصادقة'
    },
    'update_data': {'en': 'Update Data', 'ar': 'تحديث البيانات'},
    'your_details': {'en': 'Your details', 'ar': 'بياناتك'},
    'save_changes': {'en': 'Save changes', 'ar': 'حفظ التعديلات'},
    'change_photo': {'en': 'Change photo', 'ar': 'تغيير الصورة'},
    'account': {'en': 'Account', 'ar': 'الحساب'},
    'email_cannot_change': {
      'en': 'This is the address you sign in with.',
      'ar': 'ده الإيميل اللي بتسجل بيه الدخول.'
    },
    'select_date': {'en': 'Select a date', 'ar': 'اختار تاريخ'},
    'go_to_film': {'en': 'Go to Film', 'ar': 'الذهاب إلى الفيلم'},
    'cache': {'en': 'Cache', 'ar': 'الكاش'},
    'clear_cache': {'en': 'Clear Cache', 'ar': 'مسح الكاش'},
    'clear_cache_confirmation': {
      'en': 'Are you sure you want to clear the app cache?',
      'ar': 'هل أنت متأكد أنك تريد مسح ذاكرة التخزين المؤقت للتطبيق؟'
    },
    'cache_cleared': {'en': 'Cache cleared', 'ar': 'تم مسح الكاش'},
    'clear_history': {'en': 'Clear History', 'ar': 'مسح السجل'},
    'clear_history_confirmation': {
      'en': 'Are you sure you want to clear your watch history?',
      'ar': 'هل أنت متأكد أنك تريد مسح سجل المشاهدة الخاص بك؟'
    },
    'history_cleared': {'en': 'History cleared', 'ar': 'تم مسح السجل'},
    'phone': {'en': 'Phone', 'ar': 'رقم الهاتف'},
    'about_me': {'en': 'About Me', 'ar': 'عني'},
    'date_of_birth': {'en': 'Date of Birth', 'ar': 'تاريخ الميلاد'},
    'gender': {'en': 'Gender', 'ar': 'الجنس'},
    'male': {'en': 'Male', 'ar': 'ذكر'},
    'female': {'en': 'Female', 'ar': 'أنثى'},
    'select_gender': {'en': 'Select Gender', 'ar': 'اختر الجنس'},
    'pick_avatar': {'en': 'Pick Avatar', 'ar': 'اختر صورة'},
    'enter_your_name': {'en': 'Enter your name', 'ar': 'أدخل اسمك'},
    'enter_phone_number': {'en': 'Enter phone number', 'ar': 'أدخل رقم الهاتف'},
    'reset_password': {'en': 'Reset Password', 'ar': 'إعادة تعيين كلمة المرور'},
    'change_password': {'en': 'Change Password', 'ar': 'تغيير كلمة المرور'},
    'change_email': {'en': 'Change Email', 'ar': 'تغيير البريد الإلكتروني'},
    'enter_password': {'en': 'Enter Password', 'ar': 'أدخل كلمة المرور'},
    'enter_new_email': {
      'en': 'Enter New Email',
      'ar': 'أدخل بريداً إلكترونياً جديداً'
    },
    'new_email': {'en': 'New Email', 'ar': 'البريد الإلكتروني الجديد'},
    'email_verification_sent': {
      'en': 'Email verification link sent. Please check your email.',
      'ar': 'تم إرسال رابط التحقق. يرجى فحص بريدك الإلكتروني.'
    },
    'current_password': {'en': 'Current Password', 'ar': 'كلمة المرور الحالية'},
    'new_password': {'en': 'New Password', 'ar': 'كلمة المرور الجديدة'},
    'confirm_password': {'en': 'Confirm Password', 'ar': 'تأكيد كلمة المرور'},
    'change': {'en': 'Change', 'ar': 'تغيير'},
    'enter_current_password': {
      'en': 'Please enter current password',
      'ar': 'يرجى إدخال كلمة المرور الحالية'
    },
    'enter_new_password': {
      'en': 'Please enter new password',
      'ar': 'يرجى إدخال كلمة المرور الجديدة'
    },
    'passwords_not_match': {
      'en': 'Passwords do not match',
      'ar': 'كلمات المرور غير متطابقة'
    },
    'user_not_found': {'en': 'User not found', 'ar': 'المستخدم غير موجود'},
    'incorrect_password': {
      'en': 'Current password is incorrect',
      'ar': 'كلمة المرور الحالية غير صحيحة'
    },
    'password_changed': {
      'en': 'Password changed successfully',
      'ar': 'تم تغيير كلمة المرور بنجاح'
    },
    'error': {'en': 'Error', 'ar': 'خطأ'},
    'error_occurred': {'en': 'An error occurred', 'ar': 'حدث خطأ'},
    'user_disabled': {
      'en': 'This user account has been disabled',
      'ar': 'تم تعطيل هذا الحساب'
    },
    'network_error': {
      'en': 'Network error, check your connection and try again',
      'ar': 'خطأ في الشبكة، تحقق من الاتصال وحاول مرة أخرى'
    },
    'security_verification_issue': {
      'en':
          'Security verification issue, try again later or use a different network',
      'ar': 'مشكلة في التحقق من الأمان، حاول لاحقاً أو استخدم شبكة مختلفة'
    },
    'invalid_email': {
      'en': 'Invalid email address',
      'ar': 'عنوان بريد إلكتروني غير صحيح'
    },
    'too_many_requests': {
      'en': 'Too many attempts, try again later',
      'ar': 'محاولات كثيرة جداً، يرجى المحاولة لاحقاً'
    },
    'email_already_in_use': {
      'en': 'The email is already in use',
      'ar': 'البريد الإلكتروني مستخدم بالفعل'
    },
    'weak_password': {'en': 'Weak password', 'ar': 'كلمة مرور ضعيفة'},
    'movie_deleted_successfully': {
      'en': 'Movie deleted successfully',
      'ar': 'تم حذف الفيلم بنجاح'
    },
    'changes_saved_successfully': {
      'en': 'Changes saved successfully',
      'ar': 'تم حفظ التغييرات بنجاح'
    },
    'password_reset_sent': {
      'en': 'Password reset link has been sent to your email',
      'ar': 'تم إرسال رابط إعادة تعيين كلمة المرور إلى بريدك الإلكتروني'
    },
    'verify_email': {'en': 'Verify Email', 'ar': 'تحقق من البريد الإلكتروني'},
    'forgot_password_description': {
      'en':
          'Enter your email address and we will send you a link to reset your password.',
      'ar':
          'أدخل عنوان بريدك الإلكتروني وسنرسل لك رابطاً لإعادة تعيين كلمة المرور.'
    },
    'image_not_found': {
      'en': 'Image not found or failed to load',
      'ar': 'لم يتم العثور على الصورة أو فشل تحميلها'
    },
    'results': {'en': 'results', 'ar': 'نتائج'},
    'no_results': {'en': 'No results found', 'ar': 'لم يتم العثور على نتائج'},
    'assistant_can_do': {
      'en': 'I can find films by genre, by year or decade, by how long you have, '
          'or something like a film you name. I am not a general assistant.',
      'ar': 'أقدر أجيب لك أفلام حسب النوع، أو السنة أو العقد، أو حسب الوقت اللي عندك، '
          'أو حاجة شبه فيلم تسميه. أنا مش مساعد عام.',
    },
    'assistant_no_such_film': {
      'en': 'I could not find a film called %s.',
      'ar': 'مفيش فيلم بالاسم ده: %s.',
    },
    'assistant_nothing_like': {
      'en': 'Nothing similar to %s passed your content filter.',
      'ar': 'مفيش حاجة شبه %s عدّت فلتر المحتوى.',
    },
    'assistant_because_like': {
      'en': 'Because it is like %s',
      'ar': 'لأنه شبه %s',
    },
    'assistant_nothing_found': {
      'en': 'Nothing matched that. Try a genre, a year, or a shorter running time.',
      'ar': 'مفيش حاجة طابقت ده. جرّب نوع، أو سنة، أو مدة أقصر.',
    },
    'assistant_after': {'en': 'after', 'ar': 'بعد'},
    'assistant_ask': {
      'en': 'What are you in the mood for? Pick one, or tell me a genre, a year, '
          'or how long you have.',
      'ar': 'عايز تشوف إيه؟ اختار واحدة، أو قولّي نوع، أو سنة، أو الوقت اللي عندك.',
    },
    'assistant_choice_comedy': {'en': 'Something funny', 'ar': 'حاجة تضحّك'},
    'assistant_choice_comedy_message': {
      'en': 'something funny',
      'ar': 'حاجة مضحكة',
    },
    'assistant_choice_action': {'en': 'Something action', 'ar': 'حاجة أكشن'},
    'assistant_choice_action_message': {
      'en': 'an action film',
      'ar': 'فيلم أكشن',
    },
    'assistant_choice_surprise': {'en': 'Surprise me', 'ar': 'فاجئني'},
    'assistant_choice_surprise_message': {'en': 'surprise me', 'ar': 'فاجئني'},
    'assistant_ask_again': {
      'en': 'I still could not tell what you want. Pick one of these, or name a '
          'genre, a year, or a film you liked.',
      'ar': 'لسه مش قادر أفهم طلبك. اختار واحدة من دول، أو قولّي نوع، أو سنة، '
          'أو فيلم عجبك.',
    },
    'assistant_choice_nineties': {'en': 'From the nineties', 'ar': 'من التسعينات'},
    'assistant_choice_nineties_message': {
      'en': 'something from the nineties',
      'ar': 'حاجة من التسعينات',
    },
    'assistant_choice_2010s': {'en': 'From the 2010s', 'ar': 'من العشرينات'},
    'assistant_choice_2010s_message': {
      'en': 'something from the 2010s',
      'ar': 'حاجة من العشرينات',
    },
    'assistant_more_like': {'en': 'More like these', 'ar': 'زي دول كمان'},
    'assistant_more_like_asked': {'en': 'More like %s', 'ar': 'زي %s كمان'},
    'assistant_title': {'en': 'Ask Streamix', 'ar': 'اسأل ستريمكس'},
    'assistant_hint': {
      'en': 'What do you feel like watching?',
      'ar': 'عايز تشوف إيه؟',
    },
    'assistant_send': {'en': 'Send', 'ar': 'ابعت'},
    'assistant_thinking': {'en': 'Looking…', 'ar': 'بيدوّر…'},
    'assistant_try': {'en': 'Try one of these', 'ar': 'جرّب واحدة من دول'},
    'assistant_example_90s': {
      'en': 'funny films from the 90s',
      'ar': 'أفلام مضحكة من التسعينات',
    },
    'assistant_example_like': {
      'en': 'something like Inception',
      'ar': 'حاجة زي Inception',
    },
    'assistant_examples': {
      'en': 'Try: funny films from the 90s · something like Inception · under 100 minutes',
      'ar': 'جرّب: أفلام مضحكة من التسعينات · حاجة زي Inception · أقل من 100 دقيقة',
    },
    'assistant_before': {'en': 'before', 'ar': 'قبل'},
    'assistant_under': {'en': 'under', 'ar': 'أقل من'},
    'top_rated': {'en': 'Top Rated', 'ar': 'الأعلى تقييماً'},
    'recent_top_rated': {
      'en': 'Highest rated in recent years',
      'ar': 'الأعلى تقييمًا في السنين الأخيرة'
    },
    // Genres
    'Action': {'en': 'Action', 'ar': 'أكشن'},
    'Comedy': {'en': 'Comedy', 'ar': 'كوميدي'},
    'Drama': {'en': 'Drama', 'ar': 'دراما'},
    'Horror': {'en': 'Horror', 'ar': 'رعب'},
    'Thriller': {'en': 'Thriller', 'ar': 'إثارة'},
    'Adventure': {'en': 'Adventure', 'ar': 'مغامرة'},
    'Fantasy': {'en': 'Fantasy', 'ar': 'خيال'},
    'Romance': {'en': 'Romance', 'ar': 'رومانسي'},
    'Animation': {'en': 'Animation', 'ar': 'رسوم متحركة'},
    'Sci-Fi': {'en': 'Sci-Fi', 'ar': 'خيال علمي'},
    'Science Fiction': {'en': 'Science Fiction', 'ar': 'خيال علمي'},
    'Crime': {'en': 'Crime', 'ar': 'جريمة'},
    'Documentary': {'en': 'Documentary', 'ar': 'وثائقي'},
    'Family': {'en': 'Family', 'ar': 'عائلي'},
    'Biography': {'en': 'Biography', 'ar': 'سيرة'},
    'History': {'en': 'History', 'ar': 'تاريخ'},
    'Mystery': {'en': 'Mystery', 'ar': 'غموض'},
    'Sport': {'en': 'Sport', 'ar': 'رياضة'},
    'War': {'en': 'War', 'ar': 'حرب'},
    'Western': {'en': 'Western', 'ar': 'غربي'},
    'authentication_success': {
      'en': 'Authentication successful',
      'ar': 'تم التحقق بنجاح'
    },
    'too_many_attempts': {
      'en': 'Too many login attempts. Please try again later.',
      'ar': 'عدد كبير جداً من محاولات الدخول. يرجى المحاولة لاحقاً.'
    },
    'email_not_verified': {
      'en': 'Please verify your email before logging in',
      'ar': 'يرجى التحقق من بريدك الإلكتروني قبل تسجيل الدخول'
    },
    'email_verification_required': {
      'en': 'Email Verification Required',
      'ar': 'التحقق من البريد الإلكتروني مطلوب'
    },
    'please_verify_email_message': {
      'en':
          'Please verify your email address to continue. Check your inbox for the verification link.',
      'ar':
          'يرجى التحقق من عنوان بريدك الإلكتروني للمتابعة. تحقق من صندوق الوارد الخاص بك للحصول على رابط التحقق.'
    },
    'dismiss': {'en': 'Dismiss', 'ar': 'إغلاق'},
    'resend_verification_email': {
      'en': 'Resend Verification Email',
      'ar': 'إعادة إرسال بريد التحقق'
    },
    'verification_email_resent': {
      'en': 'Verification email sent! Check your inbox.',
      'ar': 'تم إرسال بريد التحقق! تحقق من صندوق الوارد الخاص بك.'
    },
    'login_successful': {
      'en': 'Login successful!',
      'ar': 'تم تسجيل الدخول بنجاح!'
    },
    'confirm_delete': {'en': 'Confirm Delete', 'ar': 'تأكيد الحذف'},
    'remove_from': {'en': 'Remove from', 'ar': 'إزالة من'},
    'delete': {'en': 'Delete', 'ar': 'حذف'},
    'removed_successfully': {
      'en': 'removed successfully',
      'ar': 'تم حذفه بنجاح'
    },
    'welcome_chatbot': {
      'en':
          '🎬 Welcome!\nTry: "Show me an action movie" or "A movie like Avatar"',
      'ar': '🎬 أهلاً بك!\nجرب: "أرني فيلم أكشن" أو "فيلم مثل Avatar"'
    },
    'try_action_movie': {
      'en': 'Try: "Show me an action movie"',
      'ar': 'جرب: "أرني فيلم أكشن"'
    },
    'try_similar_movie': {
      'en': 'or "A movie like Avatar"',
      'ar': 'أو "فيلم مثل Avatar"'
    },
  };

  String t(String key) {
    final lang = _currentLocale.languageCode;
    return translations[key]?[lang] ?? translations[key]?['en'] ?? key;
  }

  /// Nouns that follow a number. Arabic agrees the noun with the number, so
  /// "216 تصويت" is wrong and "216 تصويتًا" is right. Each noun carries its
  /// own six forms and [count] picks one, so no screen has to know the rule.
  ///
  /// Categories follow CLDR for Arabic: zero, one, two, few (3-10 modulo 100),
  /// many (11-99), other (100 and above).
  static const Map<String, Map<String, String>> countedNouns = {
    'votes': {
      'en_one': '%n vote',
      'en_other': '%n votes',
      'zero': 'لا تصويت',
      'one': 'تصويت واحد',
      'two': 'تصويتان',
      'few': '%n تصويتات',
      'many': '%n تصويتًا',
      'other': '%n تصويت',
    },
    'season_count': {
      'en_one': '%n season',
      'en_other': '%n seasons',
      'zero': 'لا مواسم',
      'one': 'موسم واحد',
      'two': 'موسمان',
      'few': '%n مواسم',
      'many': '%n موسمًا',
      'other': '%n موسم',
    },
    'episode_count': {
      'en_one': '%n episode',
      'en_other': '%n episodes',
      'zero': 'لا حلقات',
      'one': 'حلقة واحدة',
      'two': 'حلقتان',
      'few': '%n حلقات',
      'many': '%n حلقةً',
      'other': '%n حلقة',
    },
    'rate_stars': {
      'en_one': 'Rate %n star',
      'en_other': 'Rate %n stars',
      'zero': 'قيّم بدون نجوم',
      'one': 'قيّم نجمة واحدة',
      'two': 'قيّم نجمتين',
      'few': 'قيّم %n نجوم',
      'many': 'قيّم %n نجمةً',
      'other': 'قيّم %n نجمة',
    },
  };

  /// The plural category Arabic uses for [n].
  static String pluralCategory(int n) {
    if (n == 0) return 'zero';
    if (n == 1) return 'one';
    if (n == 2) return 'two';
    final m = n.abs() % 100;
    if (m >= 3 && m <= 10) return 'few';
    if (m >= 11 && m <= 99) return 'many';
    return 'other';
  }

  static const List<String> _arabicMonths = [
    'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
    'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
  ];

  static const List<String> _englishMonths = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];

  /// Arabic-Indic digits, which is how a date reads in Arabic.
  static String arabicDigits(String value) {
    const western = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];
    const arabic = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    var out = value;
    for (var i = 0; i < western.length; i++) {
      out = out.replaceAll(western[i], arabic[i]);
    }
    return out;
  }

  /// A date the way a person reads it: "2 September 1964" in English,
  /// "٢ سبتمبر ١٩٦٤" in Arabic. TMDb sends yyyy-mm-dd; anything else is
  /// returned untouched rather than mangled.
  String formatDate(String? iso) {
    if (iso == null || iso.length < 10) return iso ?? '';
    final parts = iso.substring(0, 10).split('-');
    if (parts.length != 3) return iso;
    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    final day = int.tryParse(parts[2]);
    if (year == null || month == null || day == null) return iso;
    if (month < 1 || month > 12) return iso;
    if (_currentLocale.languageCode == 'ar') {
      // Latin digits, like the ratings, years and counts beside it. The app
      // prints 8.5 and 2011 in Latin digits everywhere, so the date matches
      // them rather than being the one place that switches system.
      return '$day ${_arabicMonths[month - 1]} $year';
    }
    return '$day ${_englishMonths[month - 1]} $year';
  }

  /// Countries as Arabic reads them. Finite and factual: a birthplace arrives
  /// as "City, Country", TMDb often leaves the country in English, and a
  /// country name has one right answer where a city transliteration does not.
  static const Map<String, String> _arabicCountries = {
    'egypt': 'مصر',
    'lebanon': 'لبنان',
    'syria': 'سوريا',
    'jordan': 'الأردن',
    'iraq': 'العراق',
    'saudi arabia': 'السعودية',
    'united arab emirates': 'الإمارات',
    'qatar': 'قطر',
    'kuwait': 'الكويت',
    'bahrain': 'البحرين',
    'oman': 'عُمان',
    'yemen': 'اليمن',
    'palestine': 'فلسطين',
    'palestinian territory': 'فلسطين',
    'israel': 'إسرائيل',
    'turkey': 'تركيا',
    'iran': 'إيران',
    'morocco': 'المغرب',
    'algeria': 'الجزائر',
    'tunisia': 'تونس',
    'libya': 'ليبيا',
    'sudan': 'السودان',
    'mauritania': 'موريتانيا',
    'somalia': 'الصومال',
    'djibouti': 'جيبوتي',
    'comoros': 'جزر القمر',
    'united states of america': 'الولايات المتحدة',
    'united states': 'الولايات المتحدة',
    'usa': 'الولايات المتحدة',
    'canada': 'كندا',
    'mexico': 'المكسيك',
    'brazil': 'البرازيل',
    'argentina': 'الأرجنتين',
    'chile': 'تشيلي',
    'colombia': 'كولومبيا',
    'peru': 'بيرو',
    'venezuela': 'فنزويلا',
    'uruguay': 'أوروغواي',
    'cuba': 'كوبا',
    'united kingdom': 'المملكة المتحدة',
    'england': 'إنجلترا',
    'scotland': 'اسكتلندا',
    'wales': 'ويلز',
    'northern ireland': 'أيرلندا الشمالية',
    'ireland': 'أيرلندا',
    'france': 'فرنسا',
    'germany': 'ألمانيا',
    'italy': 'إيطاليا',
    'spain': 'إسبانيا',
    'portugal': 'البرتغال',
    'netherlands': 'هولندا',
    'belgium': 'بلجيكا',
    'switzerland': 'سويسرا',
    'austria': 'النمسا',
    'sweden': 'السويد',
    'norway': 'النرويج',
    'denmark': 'الدنمارك',
    'finland': 'فنلندا',
    'iceland': 'آيسلندا',
    'poland': 'بولندا',
    'czech republic': 'التشيك',
    'czechia': 'التشيك',
    'slovakia': 'سلوفاكيا',
    'hungary': 'المجر',
    'romania': 'رومانيا',
    'bulgaria': 'بلغاريا',
    'greece': 'اليونان',
    'croatia': 'كرواتيا',
    'serbia': 'صربيا',
    'slovenia': 'سلوفينيا',
    'bosnia and herzegovina': 'البوسنة والهرسك',
    'albania': 'ألبانيا',
    'ukraine': 'أوكرانيا',
    'russia': 'روسيا',
    'belarus': 'بيلاروسيا',
    'lithuania': 'ليتوانيا',
    'latvia': 'لاتفيا',
    'estonia': 'إستونيا',
    'georgia': 'جورجيا',
    'armenia': 'أرمينيا',
    'azerbaijan': 'أذربيجان',
    'kazakhstan': 'كازاخستان',
    'uzbekistan': 'أوزبكستان',
    'afghanistan': 'أفغانستان',
    'pakistan': 'باكستان',
    'india': 'الهند',
    'bangladesh': 'بنغلاديش',
    'sri lanka': 'سريلانكا',
    'nepal': 'نيبال',
    'china': 'الصين',
    'hong kong': 'هونغ كونغ',
    'taiwan': 'تايوان',
    'japan': 'اليابان',
    'south korea': 'كوريا الجنوبية',
    'north korea': 'كوريا الشمالية',
    'mongolia': 'منغوليا',
    'vietnam': 'فيتنام',
    'thailand': 'تايلاند',
    'malaysia': 'ماليزيا',
    'singapore': 'سنغافورة',
    'indonesia': 'إندونيسيا',
    'philippines': 'الفلبين',
    'cambodia': 'كمبوديا',
    'myanmar': 'ميانمار',
    'australia': 'أستراليا',
    'new zealand': 'نيوزيلندا',
    'south africa': 'جنوب أفريقيا',
    'nigeria': 'نيجيريا',
    'ghana': 'غانا',
    'kenya': 'كينيا',
    'ethiopia': 'إثيوبيا',
    'senegal': 'السنغال',
    'cameroon': 'الكاميرون',
    'ivory coast': 'ساحل العاج',
    "cote d'ivoire": 'ساحل العاج',
    'zimbabwe': 'زيمبابوي',
    'uganda': 'أوغندا',
    'tanzania': 'تنزانيا',
    'angola': 'أنغولا',
    'mozambique': 'موزمبيق',
    'democratic republic of the congo': 'الكونغو الديمقراطية',
    'congo': 'الكونغو',
  };

  /// A birthplace on an Arabic page: the country alone when we hold its Arabic
  /// name, because a mixed "Beirut, Lebanon" reads as a defect. A place with no
  /// country part, or a country we do not hold, is left exactly as TMDb sent it.
  String localizePlace(String? place) {
    final value = (place ?? '').trim();
    if (value.isEmpty) return '';
    if (_currentLocale.languageCode != 'ar') return value;
    final parts = value.split(',').map((p) => p.trim()).where((p) => p.isNotEmpty).toList();
    if (parts.length < 2) return value;
    final country = parts.last.toLowerCase();
    return _arabicCountries[country] ?? value;
  }

  /// A biography fit to read on this page.
  ///
  /// TMDb's Arabic biographies are often a machine translation carrying the
  /// bracketed citation markers and the English film titles inline, which comes
  /// out as scrambled prose on a right-to-left page. The markers go, the Latin
  /// runs go, and if what is left is too little to read, the page shows no
  /// biography at all rather than a paragraph of noise.
  String cleanBiography(String raw) {
    var text = raw.replaceAll(RegExp(r'\[\s*\d+\s*\]'), ' ');
    if (_currentLocale.languageCode == 'ar') {
      text = text.replaceAll(RegExp(r"[A-Za-z][A-Za-z0-9'’\-\.:]*"), ' ');
      text = text.replaceAll(RegExp(r'\(\s*\)|\[\s*\]'), ' ');
      text = text.replaceAll(RegExp(r'\s+'), ' ');
      text = text.replaceAll(RegExp(r'\s+([،,.!؟:])'), r'$1');
      text = text.trim();
      final arabic = RegExp(r'[\u0600-\u06FF]').allMatches(text).length;
      if (arabic < 40) return '';
      return text;
    }
    return text.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// A running time, in the reader's language: "2h 30m" in English,
  /// "2 س 30 د" in Arabic. Never leaves Latin hour and minute letters on an
  /// Arabic page.
  String runtimeLabel(int minutes) {
    if (minutes <= 0) return '';
    final hours = minutes ~/ 60;
    final rest = minutes % 60;
    final isAr = _currentLocale.languageCode == 'ar';
    final h = isAr ? 'س' : 'h';
    final m = isAr ? 'د' : 'm';
    // Arabic sets the unit off from the number; English closes it up.
    String unit(String u) => isAr ? ' $u' : u;
    if (hours == 0) return '$rest${unit(m)}';
    if (rest == 0) return '$hours${unit(h)}';
    return '$hours${unit(h)} $rest${unit(m)}';
  }

  /// A number with its counted noun, agreed for the current language.
  /// Keys come from [countedNouns].
  String count(String noun, int n) {
    final forms = countedNouns[noun];
    if (forms == null) return '$n';
    if (_currentLocale.languageCode != 'ar') {
      final form = n == 1 ? (forms['en_one'] ?? forms['en_other']) : forms['en_other'];
      return (form ?? '%n').replaceAll('%n', '$n');
    }
    final form = forms[pluralCategory(n)] ?? forms['other']!;
    return form.replaceAll('%n', '$n');
  }

  static void switchLanguage(Locale locale) {
    _instance.setLocale(locale);
  }
}
