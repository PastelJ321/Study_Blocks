#!/usr/bin/env python3
"""The single local Release entry point. Publish only after all validations pass."""
from pathlib import Path
from datetime import datetime
from zoneinfo import ZoneInfo
import hashlib,json,os,plistlib,shutil,subprocess,tempfile

ROOT=Path(__file__).resolve().parents[1]
OUTPUTS={'StudyBlocks.app','StudyBlocks-macOS.zip','build-info.json','SHA256SUMS.txt'}
def command(args,**kw):
 return subprocess.run(args,cwd=ROOT,check=True,**kw)
def git(*args):
 return subprocess.check_output(['git',*args],cwd=ROOT,text=True).strip()
def sha(path):return hashlib.sha256(path.read_bytes()).hexdigest()
def publish(stage:Path,destination:Path,previous:Path):
 """A failed build never changes dist; recover the previous directory if replacement fails."""
 if destination.exists() and not set(p.name for p in destination.iterdir())<=OUTPUTS:
  raise RuntimeError('dist에 빌드 산출물이 아닌 파일이 있습니다. 기존 파일은 변경하지 않았습니다.')
 if previous.exists():
  raise RuntimeError('이전 게시의 복구 경로가 남아 있습니다. build/.previous-dist를 먼저 확인해 주세요.')
 existed=destination.exists()
 if existed:os.rename(destination,previous)
 try:os.rename(stage,destination)
 except BaseException:
  if existed:os.rename(previous,destination)
  raise
 if existed:shutil.rmtree(previous)
def main():
 os.chdir(ROOT);build=ROOT/'build';build.mkdir(exist_ok=True)
 destination=ROOT/'dist';previous=build/'.previous-dist'
 if previous.exists() and not destination.exists():os.rename(previous,destination)
 commit=git('rev-parse','HEAD');branch=git('branch','--show-current')
 dirty=bool(git('status','--porcelain','--untracked-files=normal'))
 built=datetime.now(ZoneInfo('Asia/Seoul')).isoformat(timespec='seconds')
 command(['python3','Tools/generate_project.py'])
 log=build/'release-build.log'
 with log.open('w') as output:
  command(['xcodebuild','-project','StudyBlocks.xcodeproj','-scheme','StudyBlocks','-configuration','Release','-derivedDataPath','build/DerivedData','-destination','generic/platform=macOS','ARCHS=arm64 x86_64','ONLY_ACTIVE_ARCH=NO','OTHER_SWIFT_FLAGS=$(inherited) -disable-sandbox','build'],stdout=output,stderr=subprocess.STDOUT)
 with tempfile.TemporaryDirectory(prefix='.dist-stage-',dir=build) as folder:
  stage=Path(folder)/'dist';stage.mkdir();app=stage/'StudyBlocks.app'
  command(['/usr/bin/ditto',str(build/'DerivedData/Build/Products/Release/StudyBlocks.app'),str(app)])
  info_path=app/'Contents/Info.plist';info=plistlib.loads(info_path.read_bytes())
  info.update(SBCommit=commit,SBBranch=branch,SBDirty=str(dirty).lower(),SBBuiltAt=built,SBDevelopmentID=f"{info['CFBundleShortVersionString']}-dev.{commit[:7]}"+('.modified' if dirty else ''))
  info_path.write_bytes(plistlib.dumps(info))
  command(['/usr/bin/codesign','--force','--sign','-','--options','runtime','--timestamp=none',str(app)])
  command(['/usr/bin/codesign','--verify','--deep','--strict',str(app)])
  executable=app/'Contents/MacOS'/info['CFBundleExecutable']
  arch=subprocess.check_output(['/usr/bin/lipo','-archs',str(executable)],text=True).split()
  if set(arch)!={'arm64','x86_64'}:raise RuntimeError(f'Universal 아키텍처 불일치: {arch}')
  zip_path=stage/'StudyBlocks-macOS.zip'
  command(['/usr/bin/ditto','-c','-k','--sequesterRsrc','--keepParent',str(app),str(zip_path)])
  command(['/usr/bin/unzip','-tq',str(zip_path)])
  report=dict(commit=commit,branch=branch,dirty=dirty,version=info['CFBundleShortVersionString'],build=info['CFBundleVersion'],developmentID=info['SBDevelopmentID'],builtAt=built,architectures=sorted(arch),signing='ad-hoc; verified; not notarized',zipSHA256=sha(zip_path),executableSHA256=sha(executable),bundleIdentifier=info['CFBundleIdentifier'])
  (stage/'build-info.json').write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n')
  (stage/'SHA256SUMS.txt').write_text('\n'.join(f'{sha(stage/name)}  {name}' for name in ['StudyBlocks-macOS.zip','StudyBlocks.app/Contents/MacOS/'+info['CFBundleExecutable'],'build-info.json'])+'\n')
  publish(stage,destination,previous)
 print('앱: '+str(destination/'StudyBlocks.app'))
 print('ZIP: '+str(destination/'StudyBlocks-macOS.zip'))
 print('빌드: '+str(destination/'build-info.json'))
 print('소스: '+commit+(' (변경사항 포함)' if dirty else ''))
if __name__=='__main__':
 try:main()
 except Exception as error:
  print(f'빌드 실패: {error}\n기존 dist는 보존됩니다. 로그: build/release-build.log',file=__import__('sys').stderr)
  raise SystemExit(1)
