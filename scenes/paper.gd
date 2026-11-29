extends Control

@onready var close_button: Button = $CloseButton
@onready var letter_label: RichTextLabel = $ScrollContainer/VBoxContainer/RichTextLabel

var day_cycle_manager: DayCycleManager


func _ready() -> void:
	close_button.pressed.connect(_on_close_pressed)
	hide()
	call_deferred("_setup_day_cycle")


func _setup_day_cycle() -> void:
	day_cycle_manager = get_tree().get_first_node_in_group(
		"day_cycle_manager"
	) as DayCycleManager

	if day_cycle_manager == null:
		push_error("Paper: DayCycleManager tidak ditemukan.")
		return

	day_cycle_manager.final_day_completed.connect(_on_final_day_completed)

	# Surat pembuka hanya ditampilkan pada hari pertama.
	if day_cycle_manager.current_day == 1 and not SaveManager.has_seen_intro_letter():
		_show_first_letter()


func _show_first_letter() -> void:
	SaveManager.mark_intro_letter_seen()
	letter_label.text = """
[center][font_size=24][b]Surat dari Pak RT[/b][/font_size]
[font_size=16]Untuk Pendatang Baru[/font_size][/center]

[font_size=16]Halo, Nak![/font_size]

Selamat datang di desa kami! Saya Pak RT yang bertanggung jawab mengurus keamanan dan ketertiban warga di sini.

Belakangan ini ada sedikit masalah yang mulai mengganggu aktivitas warga. Beberapa warga kami punya kesibukan masing-masing, sehingga pertanian menjadi sepi. Apalagi, hama pertanian mulai meresahkan.

Nah, karena kamu sudah berada di sini, bagaimana kalau kamu ikut menggarap lahanmu seperti warga lainnya?

[font_size=18][b]Ada satu hal penting![/b][/font_size]

Hama biasanya mulai keluar ketika malam tiba. Mereka bisa menyerang tanaman, merusak ladang, bahkan mengganggu persediaan makanan warga.

[color=brown][b]Jangan sampai tanaman dirusak hama![/b][/color]

Kamu bisa memasang pagar, menyiapkan perlengkapan, atau meminta bantuan warga.

Dan ingat...

[center][i][b]Jangan sampai kamu terlalu sibuk bertani sampai lupa memperhatikan waktu![/b][/i][/center]

[right]Salam hangat,
[b]Pak RT[/b][/right]
"""
	letter_label.scroll_to_line(0)
	show()


func _on_final_day_completed() -> void:
	letter_label.text = """
[center][font_size=24][b]Surat dari Pak RT[/b][/font_size]
[font_size=16]Terima Kasih atas Bantuanmu[/font_size][/center]

Halo, Nak!

Akhirnya tugasmu menjaga desa dan ladang telah selesai. Berkat kerja keras dan keberanianmu, ancaman hama berhasil kita hadapi.

Warga desa sangat berterima kasih atas semua yang telah kamu lakukan. Ladang-ladang kini bisa kembali dirawat dengan tenang.

Kamu sudah membuktikan bahwa ketekunan dan keberanian dapat membawa perubahan besar bagi desa ini.

[center][font_size=18][b]Sekali lagi, terima kasih![/b][/font_size][/center]

Semoga perjalananmu selanjutnya menyenangkan. Kamu akan selalu menjadi bagian dari desa ini.

[right]Salam hangat,
[b]Pak RT[/b][/right]
"""
	letter_label.scroll_to_line(0)
	show()


func _on_close_pressed() -> void:
	hide()
