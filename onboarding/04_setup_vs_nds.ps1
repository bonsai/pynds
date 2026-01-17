$projectName = "NDS_Python_Project"
$targetName = "hw"
$devkitPath = "C:/devkitPro"

New-Item -ItemType Directory -Force -Path "source", "pycode", "include" | Out-Null

$pyLines = @(
    'import nds',
    'print("Hello VS Community!")',
    'print("Python on DS is fun.")',
    'while True:',
    '    pass'
)
$pyLines | Set-Content -Path "pycode/main.py" -Encoding utf8

$cLines = @(
    '#include <nds.h>',
    '#include <stdio.h>',
    '',
    'int main(void) {',
    '    consoleDemoInit();',
    '    printf("Initializing Python...\n");',
    '    printf("Hello World from C Launcher\n");',
    '    while(1) {',
    '        swiWaitForVBlank();',
    '    }',
    '}'
)
$cLines | Set-Content -Path "source/main.c" -Encoding utf8

$mkLines = @(
    'ifeq ($(strip $(DEVKITARM)),)',
    '$(error "Please set DEVKITARM in your environment.")',
    'endif',
    "TARGET      := $targetName",
    'BUILD       := build',
    'SOURCES     := source',
    'DATA        := pycode',
    'INCLUDES    := include',
    'LIBS        := -lnds9',
    'include $(DEVKITARM)/ds_rules'
)
$mkLines | Set-Content -Path "Makefile" -Encoding ascii

$projectGuid = [guid]::NewGuid().ToString()
$includePath = "$devkitPath/libnds/include;`$(NMakeIncludeSearchPath)"

$vcxLines = @(
    '<?xml version="1.0" encoding="utf-8"?>',
    '<Project DefaultTargets="Build" xmlns="http://schemas.microsoft.com/developer/msbuild/2003">',
    '  <ItemGroup Label="ProjectConfigurations">',
    '    <ProjectConfiguration Include="Debug|Win32">',
    '      <Configuration>Debug</Configuration>',
    '      <Platform>Win32</Platform>',
    '    </ProjectConfiguration>',
    '  </ItemGroup>',
    '  <PropertyGroup Label="Globals">',
    "    <ProjectGuid>{$projectGuid}</ProjectGuid>",
    '    <Keyword>MakeFileProj</Keyword>',
    '  </PropertyGroup>',
    '  <Import Project="$(VCTargetsPath)\Microsoft.Cpp.Default.props" />',
    '  <PropertyGroup Condition="''$(Configuration)|$(Platform)''==''Debug|Win32''" Label="Configuration">',
    '    <ConfigurationType>Makefile</ConfigurationType>',
    '    <UseDebugLibraries>true</UseDebugLibraries>',
    '  </PropertyGroup>',
    '  <Import Project="$(VCTargetsPath)\Microsoft.Cpp.props" />',
    '  <PropertyGroup Condition="''$(Configuration)|$(Platform)''==''Debug|Win32''">',
    '    <NMakeBuildCommandLine>make -j4</NMakeBuildCommandLine>',
    '    <NMakeReBuildCommandLine>make clean &amp;&amp; make -j4</NMakeReBuildCommandLine>',
    '    <NMakeCleanCommandLine>make clean</NMakeCleanCommandLine>',
    "    <NMakeIncludeSearchPath>$includePath</NMakeIncludeSearchPath>",
    '  </PropertyGroup>',
    '  <Import Project="$(VCTargetsPath)\Microsoft.Cpp.targets" />',
    '</Project>'
)
$vcxLines | Set-Content -Path "$projectName.vcxproj" -Encoding utf8

Write-Host "Done! Open $projectName.vcxproj in Visual Studio Community." -ForegroundColor Green
