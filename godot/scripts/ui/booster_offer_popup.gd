class_name BoosterOfferPopup
extends GamePopup
## Бустер закончился: предложение купить один за монеты (на уровне и перед стартом).

var id := "hammer"


func _init(booster_id: String = "hammer") -> void:
	id = booster_id
	title = Loc.t(String(Game.BOOSTER_INFO[id]["name"]))
	ribbon_color = Color("#35d05c")
	close_on_dim = true
	panel_width = 520.0


func _build() -> void:
	content.add_child(UiKit.icon(id, 150))
	add_text(Loc.t(String(Game.BOOSTER_INFO[id]["desc"])), 24)
	var price := Game.shop_price(int(Game.SHOP_PRICES[id]))
	var h := UiKit.hbox(8)
	h.add_child(UiKit.ink_label(Loc.t("Твои монеты:"), 24, Palette.INK_SOFT))
	h.add_child(UiKit.icon("coin", 36))
	h.add_child(UiKit.ink_label(UiKit.format_int(Game.coins), 26))
	content.add_child(h)
	if Game.coins >= price:
		var b := add_button(Loc.t("Купить за %d") % price, "green", func() -> void:
			if not _closing and Game.buy_booster(id):
				Sfx.play("coin")
				close("bought"), "coin", 34)
		b.name = "BuyOffer"
	else:
		add_text(Loc.t("Не хватает монет: %d. Их дают за уровни и задания!") % (price - Game.coins), 22, Palette.INK_SOFT)
		add_button(Loc.t("Понятно"), "blue", func() -> void: close(null), "", 34)
