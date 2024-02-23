@echo off
rem Copyright 2024 by Swiss Post, Information Technology Services

rem Script to execute the online secure-data-manager.

rem ##########################
rem ########## Main ##########
rem ##########################

rem Starting secure-data-manager backend.
start /B backend-server.bat startup

rem Starting online secure-data-manager frontend.
cd ../secure-data-manager-frontend/
npm run start:online