#!/usr/bin/env python3
"""Generate the two native targets without a third-party project generator."""
from pathlib import Path
import hashlib
import json
r = Path(__file__).resolve().parent.parent
objects = {}
def key(name): return hashlib.sha256(name.encode()).hexdigest()[:24].upper()
def add(object_key, isa, **fields):
    i = key(object_key); objects[i] = dict(isa=isa, **fields); return i
def file(path, kind): return add(path, 'PBXFileReference', lastKnownFileType=kind, path=path, sourceTree='<group>')
def build(name, ref, **extras): return add(name, 'PBXBuildFile', fileRef=ref, **extras)
app_files = sorted(str(p.relative_to(r)) for p in (r/'Sources/RemoteMedia').glob('*.swift'))
widget_files = ['Widgets/RemoteMediaWidget.swift', 'Sources/RemoteMedia/MediaIntents.swift']
refs = {p: file(p, 'sourcecode.swift') for p in sorted(set(app_files+widget_files))}
icon_ref = file('packaging/remote-media.icns', 'image.icns')
app_product = add('app-product', 'PBXFileReference', explicitFileType='wrapper.application', path='Remote Media.app', sourceTree='BUILT_PRODUCTS_DIR')
widget_product = add('widget-product', 'PBXFileReference', explicitFileType='wrapper.app-extension', path='RemoteMediaWidget.appex', sourceTree='BUILT_PRODUCTS_DIR')
products = add('products', 'PBXGroup', children=[app_product, widget_product], name='Products', sourceTree='<group>')
main = add('main', 'PBXGroup', children=list(refs.values())+[icon_ref,products], sourceTree='<group>')
pkg = add('package', 'XCLocalSwiftPackageReference', relativePath='.')
configs = {}
for target in ['app','widget']:
    variants=[]
    for config in ['Debug','Release']:
        settings = dict(SDKROOT='macosx', MACOSX_DEPLOYMENT_TARGET='14.0', SWIFT_VERSION='5.0',
            PRODUCT_NAME='Remote Media' if target=='app' else 'RemoteMediaWidget',
            PRODUCT_BUNDLE_IDENTIFIER='com.sgorman71.remote-media' + ('.widget' if target=='widget' else ''),
            DEVELOPMENT_TEAM='7STVD262V9', CODE_SIGN_STYLE='Manual', CODE_SIGN_IDENTITY='Apple Development',
            CODE_SIGN_ENTITLEMENTS=f'packaging/{target}.entitlements',
            INFOPLIST_FILE='packaging/info.plist' if target=='app' else 'packaging/widget-info.plist',
            GENERATE_INFOPLIST_FILE='YES', CURRENT_PROJECT_VERSION='10', MARKETING_VERSION='0.5.2',
            SWIFT_OPTIMIZATION_LEVEL='-Onone' if config=='Debug' else '-O',
            LD_RUNPATH_SEARCH_PATHS=['$(inherited)','@executable_path/../Frameworks','@executable_path/../../../../Frameworks'],
            ENABLE_HARDENED_RUNTIME='YES', ENABLE_APP_SANDBOX='NO' if target=='app' else 'YES',
            SWIFT_ACTIVE_COMPILATION_CONDITIONS='$(inherited)' + (' REMOTE_MEDIA_WIDGET' if target=='widget' else ''),
            SKIP_INSTALL='NO' if target=='app' else 'YES',
            APPLICATION_EXTENSION_API_ONLY='YES' if target=='widget' else 'NO')
        variants.append(add(target+config,'XCBuildConfiguration', buildSettings=settings, name=config))
    configs[target]=add(target+'configs','XCConfigurationList',buildConfigurations=variants,defaultConfigurationIsVisible='0',defaultConfigurationName='Debug')
project_configs=[]
for c in ['Debug','Release']:
    project_configs.append(add('project'+c,'XCBuildConfiguration',buildSettings={'CLANG_ENABLE_MODULES':'YES','ARCHS':'arm64','ONLY_ACTIVE_ARCH':'YES'},name=c))
project_config=add('projectconfigs','XCConfigurationList',buildConfigurations=project_configs,defaultConfigurationIsVisible='0',defaultConfigurationName='Debug')
target_ids={}
for target, paths, product in [('widget',widget_files,widget_product),('app',app_files,app_product)]:
    package_product=add(target+'package-product','XCSwiftPackageProductDependency',package=pkg,productName='RemoteMediaCore')
    package_build=add(target+'package-build','PBXBuildFile',productRef=package_product)
    sources=add(target+'sources','PBXSourcesBuildPhase',buildActionMask='2147483647',files=[build(target+p,refs[p]) for p in paths],runOnlyForDeploymentPostprocessing='0')
    frameworks=add(target+'frameworks','PBXFrameworksBuildPhase',buildActionMask='2147483647',files=[package_build],runOnlyForDeploymentPostprocessing='0')
    phases=[sources,frameworks]; deps=[]
    if target=='app':
        phases.append(add('app-resources','PBXResourcesBuildPhase',buildActionMask='2147483647',files=[build('app-icon',icon_ref)],runOnlyForDeploymentPostprocessing='0'))
        copy=add('embed','PBXCopyFilesBuildPhase',buildActionMask='2147483647',dstPath='',dstSubfolderSpec='13',files=[build('widget-embed',widget_product,settings={'ATTRIBUTES':['RemoveHeadersOnCopy']})],name='Embed App Extensions',runOnlyForDeploymentPostprocessing='0')
        phases.append(copy)
        proxy=add('proxy','PBXContainerItemProxy',containerPortal=key('project'),proxyType='1',remoteGlobalIDString=target_ids['widget'],remoteInfo='RemoteMediaWidget')
        deps=[add('widget-dependency','PBXTargetDependency',target=target_ids['widget'],targetProxy=proxy)]
    target_ids[target]=add(target+'target','PBXNativeTarget',buildConfigurationList=configs[target],buildPhases=phases,buildRules=[],dependencies=deps,name='RemoteMedia' if target=='app' else 'RemoteMediaWidget',packageProductDependencies=[package_product],productName='RemoteMedia' if target=='app' else 'RemoteMediaWidget',productReference=product,productType='com.apple.product-type.application' if target=='app' else 'com.apple.product-type.app-extension')
project=add('project','PBXProject',attributes={'LastUpgradeCheck':'2730','TargetAttributes':{i:{'CreatedOnToolsVersion':'27.3'} for i in target_ids.values()}},buildConfigurationList=project_config,compatibilityVersion='Xcode 14.0',developmentRegion='en',hasScannedForEncodings='0',knownRegions=['en','Base'],mainGroup=main,packageReferences=[pkg],productRefGroup=products,projectDirPath='',projectRoot='',targets=list(target_ids.values()))
def encode(v):
    if isinstance(v,dict): return '{\n'+'\n'.join(f'{json.dumps(k)} = {encode(x)};' for k,x in v.items())+'\n}'
    if isinstance(v,list): return '('+','.join(encode(x) for x in v)+')'
    return json.dumps(v)
project_dir=r/'RemoteMedia.xcodeproj';project_dir.mkdir(exist_ok=True)
(project_dir/'project.pbxproj').write_text('// !$*UTF8*$!\n'+encode({'archiveVersion':'1','classes':{},'objectVersion':'56','objects':objects,'rootObject':project})+'\n')
scheme=project_dir/'xcshareddata/xcschemes/RemoteMedia.xcscheme';scheme.parent.mkdir(parents=True,exist_ok=True)
ref=f'<BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{target_ids["app"]}" BuildableName="Remote Media.app" BlueprintName="RemoteMedia" ReferencedContainer="container:RemoteMedia.xcodeproj"/>'
scheme.write_text(f'''<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="2730" version="1.3">
<BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES"><BuildActionEntries><BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="YES" buildForArchiving="YES" buildForAnalyzing="YES">{ref}</BuildActionEntry></BuildActionEntries></BuildAction>
<LaunchAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.IDEFoundation.Launcher.LLDB" launchStyle="0" useCustomWorkingDirectory="NO" ignoresPersistentStateOnLaunch="NO" debugDocumentVersioning="YES"><BuildableProductRunnable runnableDebuggingMode="0">{ref}</BuildableProductRunnable></LaunchAction>
<ProfileAction buildConfiguration="Release" shouldUseLaunchSchemeArgsEnv="YES" savedToolIdentifier="" useCustomWorkingDirectory="NO" debugDocumentVersioning="YES"><BuildableProductRunnable runnableDebuggingMode="0">{ref}</BuildableProductRunnable></ProfileAction>
<AnalyzeAction buildConfiguration="Debug"/><ArchiveAction buildConfiguration="Release" revealArchiveInOrganizer="YES"/>
</Scheme>
''')
