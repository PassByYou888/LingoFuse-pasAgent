@echo off
setlocal
lazbuild.exe -B .\pascal_agent_service.lpi
if errorlevel 1 exit /b 1
lazbuild.exe -B .\pascal_agent_api.lpi
if errorlevel 1 exit /b 1
lazbuild.exe -B .\CreateHealthCheck\HealthCheck.lpi
if errorlevel 1 exit /b 1
lazbuild.exe -B .\pasagent_hub_probe.lpi
if errorlevel 1 exit /b 1
echo Pascal client and tool providers built successfully.
endlocal