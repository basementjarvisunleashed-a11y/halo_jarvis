-- Jarvis HUD for Brilliant Labs Halo (also runs on Frame, reduced).
-- Adapted from the official vision_api example frame_app.lua in
-- brilliant_sdk (commit 8825583). Protocol (single-byte message codes):
--   phone -> glasses: 0x0a text, 0x0d capture, 0x0e/0x0f exposure,
--                     0x10 tap-subscribe, 0x11 click-subscribe
--   glasses -> phone: 0x09 tap, 0x0b click (1=single 2=double 3=long),
--                     0x0c battery (via battery.min), photo stream
local data = require('data.min')
local battery = require('battery.min')
local camera = require('camera.min')
local code = require('code.min')
local plain_text = require('plain_text.min')

CAPTURE_SETTINGS_MSG = 0x0d
AUTO_EXP_SETTINGS_MSG = 0x0e
MANUAL_EXP_SETTINGS_MSG = 0x0f
TEXT_MSG = 0x0a
TAP_SUBS_MSG = 0x10
CLICK_SUBS_MSG = 0x11
TAP_MSG = 0x09
CLICK_MSG = 0x0B

local parsers = {}
parsers[CAPTURE_SETTINGS_MSG] = camera.parse_capture_settings
parsers[AUTO_EXP_SETTINGS_MSG] = camera.parse_auto_exp_settings
parsers[MANUAL_EXP_SETTINGS_MSG] = camera.parse_manual_exp_settings
parsers[TEXT_MSG] = plain_text.parse_plain_text
parsers[TAP_SUBS_MSG] = code.parse_code
parsers[CLICK_SUBS_MSG] = code.parse_code

local IS_HALO = frame.HARDWARE_VERSION ~= "Frame"

function handle_tap()
	local rc, err = pcall(frame.bluetooth.send, string.char(TAP_MSG))
	if rc == false then print(err) end
end

-- single (1), double (2), long (3). Long must stay under ~2s or Halo powers off.
function handle_click(type)
	local rc, err = pcall(frame.bluetooth.send,
		string.char(CLICK_MSG) .. string.char(type))
	if rc == false then print(err) end
end

function clear_display()
	if IS_HALO then
		frame.display.clear(0x000000)
	else
		frame.display.text(" ", 1, 1)
		frame.display.show()
	end
end

-- REA (reverse-engineering assistant) mode: phone sends control strings
-- "REA:ON"/"REA:OFF" (never drawn) and pages prefixed "REA TARGET",
-- "REA FINDINGS" or "REA NEXT". Header turns amber in REA mode.
-- Safety law: own devices/lab only; no seeds/passwords on glasses;
-- model output is a hypothesis, never proof. See docs/rea-mode.md.
local rea_mode = false
local REA_AMBER = 0xFFB000

-- Epic-speed: general capture 480px (REA/OCR 640px), instant Looking state.
-- Draw one HUD page: JARVIS header + up to 7 lines inside the round display.
function print_text(parsed_data)
	clear_display()
	if parsed_data.string == nil or parsed_data.string == " " then
		return
	end
	if IS_HALO then
		frame.display.text(rea_mode and "JARVIS REA" or "JARVIS", 84, 28, rea_mode and REA_AMBER or 0x87CEEB)
		local i = 0
		for line in parsed_data.string:gmatch("([^\n]*)\n?") do
			if line ~= "" and i < 7 then
				frame.display.text(line, 24, 56 + i * 24, 0xFFFFFF)
				i = i + 1
			end
		end
	else
		local i = 0
		for line in parsed_data.string:gmatch("([^\n]*)\n?") do
			if line ~= "" then
				frame.display.text(line, 1, i * 60 + 1)
				i = i + 1
			end
		end
		frame.display.show()
	end
end

local handlers = {}

handlers[CAPTURE_SETTINGS_MSG] = function(parsed_data)
	print_text({string = rea_mode and "REA capture..." or "Looking..."})
	local rc, err
	if IS_HALO then
		rc, err = pcall(camera.capture_and_send,
			{resolution = rea_mode and 640 or 480, quality = parsed_data.quality})
	else
		rc, err = pcall(camera.capture_and_send, parsed_data)
	end
	if rc == false then
		print(err)
		print_text({string = "Camera error"})
	end
end

handlers[AUTO_EXP_SETTINGS_MSG] = function(parsed_data)
	if not IS_HALO then
		local rc, err = pcall(camera.set_auto_exp_settings, parsed_data)
		if rc == false then print(err) end
	end
end

handlers[MANUAL_EXP_SETTINGS_MSG] = function(parsed_data)
	if not IS_HALO then
		local rc, err = pcall(camera.set_manual_exp_settings, parsed_data)
		if rc == false then print(err) end
	end
end

handlers[TEXT_MSG] = function(parsed_data)
	if parsed_data.string == "REA:ON" then
		rea_mode = true
		print_text({string = "REA TARGET\nPoint at target\nLong-click: capture\nClick: findings\n2-click: back"})
		return
	elseif parsed_data.string == "REA:OFF" then
		rea_mode = false
		print_text({string = "Jarvis ready\nLong-click: photo ask\nClick: next page\n2-click: prev page"})
		return
	end
	print_text(parsed_data)
end

handlers[TAP_SUBS_MSG] = function(parsed_data)
	if parsed_data.value == 1 then
		frame.imu.tap_callback(handle_tap)
	else
		frame.imu.tap_callback(nil)
	end
end

handlers[CLICK_SUBS_MSG] = function(parsed_data)
	if parsed_data.value == 1 then
		frame.button.single(function() handle_click(1) end)
		frame.button.double(function() handle_click(2) end)
		frame.button.long(function() handle_click(3) end)
	else
		frame.button.single(nil)
		frame.button.double(nil)
		frame.button.long(nil)
	end
end

function app_loop()
	if IS_HALO then
		frame.display.power_save(false)
		frame.camera.power_save(false)
	end
	print_text({string = "Jarvis ready\nLong-click: photo ask\nClick: next page\n2-click: prev page"})
	print("Jarvis HUD started")

	local last_batt_update = 0
	while true do
		local rc, err = pcall(function()
			local items = data.process_raw_items()
			for i = 1, #items do
				local flag = items[i][1]
				local raw = items[i][2]
				if parsers[flag] then
					local parsed = parsers[flag](raw)
					if handlers[flag] then
						handlers[flag](parsed)
					end
				end
			end

			if not IS_HALO then
				last_batt_update = battery.send_batt_if_elapsed(last_batt_update, 120)
				if camera.is_auto_exp then
					camera.run_auto_exposure()
				end
			end

			frame.sleep(0.1)
		end)
		if rc == false then
			print(err)
			clear_display()
			frame.sleep(0.04)
			break
		end
	end
end

app_loop()
