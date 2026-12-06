@echo off
set GODOT_EXE="C:\Users\Lis\Desktop\godot\Godot_v4.7.2-stable_win64.exe"
set PROJECT_DIR="C:\Users\Lis\Desktop\Game\DepthsOfAethra"
%GODOT_EXE% --headless --path %PROJECT_DIR% --script res://Scripts/tests/LeaderboardLogicTest.gd
pause