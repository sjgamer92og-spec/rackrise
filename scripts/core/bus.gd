extends Node
## Global signal bus. Systems and UI never talk directly to each other:
## they emit and listen here. This keeps every module independent and testable.

signal state_changed                      ## money/level/derived values changed
signal stats_tick(stats: Dictionary)      ## one simulation tick finished
signal notify(text: String, kind: String) ## kind: info, good, warn, bad
signal alert(text: String, kind: String)  ## sticky alert in the alert list
signal tutorial_step(step: Dictionary)    ## tutorial wants to show a step
signal tutorial_feature(feature_id: String) ## a feature just unlocked
signal quality_changed(quality: int)
signal settings_changed
signal selected_rack(info: Dictionary)
signal event_started(ev: Dictionary)
signal minigame_request(ev: Dictionary)
signal panel_request(panel_id: String)
signal photo_mode(on: bool)
