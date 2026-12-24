class_name Ads
## 廣告：只有結算頁正上方一條橫幅。規劃在 docs/廣告規劃.md。
## 沒網路、沒載到、不是手機，都當成沒有廣告，遊戲照常走。用 Godot 在電腦上開會看到外掛畫的假廣告。

# 2026-12-24 起是正式廣告（準備上架）。TestFlight 試玩時不要點廣告，點自己的廣告 AdMob 帳號可能被停權
const USE_REAL_ADS := true
const TEST_BANNER_ID := "ca-app-pub-3940256099942544/2934735716"   # Google 公開的 iOS 測試編號
const REAL_BANNER_ID := "ca-app-pub-7643759977011671/3494861482"
# 沒載到的話，隔這麼久才再要一次
const RETRY_MS := 30000

static var requests := 0          # 要過幾次廣告，自動試玩會看
static var _started := false
static var _banner: AdView
static var _loaded := false
static var _loading := false
static var _wanted := false
static var _request_ms := 0


static func start() -> void:
	if _started:
		return
	_started = true
	var config := RequestConfiguration.new()
	config.max_ad_content_rating = RequestConfiguration.MAX_AD_CONTENT_RATING_G
	MobileAds.set_request_configuration(config)
	var listener := OnInitializationCompleteListener.new()
	listener.on_initialization_complete = _on_initialized
	MobileAds.initialize(listener)


static func show_banner() -> void:
	_wanted = true
	if _banner == null:
		return
	if _loaded:
		_banner.show()
	elif not _loading and Time.get_ticks_msec() - _request_ms >= RETRY_MS:
		_load()


static func hide_banner() -> void:
	_wanted = false
	if _banner != null:
		_banner.hide()


static func is_banner_visible() -> bool:
	return _wanted and _loaded


static func _on_initialized(_status: InitializationStatus) -> void:
	_banner = AdView.new(REAL_BANNER_ID if USE_REAL_ADS else TEST_BANNER_ID, AdSize.BANNER, AdPosition.TOP)
	_banner.ad_listener.on_ad_loaded = _on_loaded
	_banner.ad_listener.on_ad_failed_to_load = _on_failed
	_banner.hide()
	_load()


static func _load() -> void:
	_loading = true
	_request_ms = Time.get_ticks_msec()
	requests += 1
	var request := AdRequest.new()
	request.extras = {"npa": "1"}   # 只要非個人化廣告
	_banner.load_ad(request)


static func _on_loaded() -> void:
	_loading = false
	_loaded = true
	# 外掛載好會自己顯示，不在結算頁就要馬上收掉
	if _wanted:
		_banner.show()
	else:
		_banner.hide()


static func _on_failed(error: LoadAdError) -> void:
	_loading = false
	push_warning("ad not loaded: %s" % ("" if error == null else error.message))
