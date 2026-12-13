from pathlib import Path
import csv, os, shutil, subprocess, sys, tempfile
from contextlib import contextmanager
root=Path(__file__).resolve().parents[1]
exe=Path(sys.argv[1]).resolve() if len(sys.argv)>1 else root/'bin'/'campus_ops.exe'
sdk=Path(os.environ.get('CANGJIE_HOME',r'D:\cangjie'))
env=dict(os.environ, CANGJIE_HOME=str(sdk))
env['PATH']=';'.join(str(sdk / s) for s in ['bin','tools/bin','tools/lib','runtime/lib/windows_x86_64_cjnative'])+';'+env['PATH']
@contextmanager
def fixture():
    with tempfile.TemporaryDirectory() as tmp:
        p=Path(tmp)
        for name in ['device.csv','workorder.csv']: shutil.copy2(root/name,p/name)
        yield p
def run(p,cmd='',report=False,rc=0):
    r=subprocess.run([str(exe)]+(['--report'] if report else []),cwd=p,env=env,input=cmd,encoding='utf-8',capture_output=True,timeout=45)
    assert r.returncode==rc,(r.returncode,r.stdout,r.stderr)
    return r.stdout
def rows(p,name):
    with (p/name).open(encoding='utf-8-sig',newline='') as f: return list(csv.DictReader(f))
def check(test):
    test(); print('PASS',test.__name__)
def report_mode():
    with fixture() as p:
        out=run(p,report=True)
        assert '设备 6 台 / 工单 6 张' in out and '选择功能' not in out
        assert out.index('图书馆  |  2  |  2') < out.index('教学楼  |  2  |  1')
        assert '已作废  |  1' in out and '1002  |  一层走廊摄像头  |  0' in out
def state_changes():
    with fixture() as p:
        data='3\n1001\nY\n6\n2001\n已完结\n0\n'
        out=run(p,data)
        assert '存在未完结工单' in out
        assert rows(p,'device.csv')[0]['status']=='正常' and rows(p,'workorder.csv')[0]['status']=='已完结'
        out=run(p,'6\n2002\n已完结\n3\n1001\nY\n0\n')
        assert not any(r['id']=='1001' for r in rows(p,'device.csv'))
        assert not any(r['device_id']=='1001' for r in rows(p,'workorder.csv'))
        assert '删除设备 1001' in (p/'operation.log').read_text('utf-8')
def validation_crud():
    with fixture() as p:
        out=run(p,'x\n1\n0\n777\n测试门禁\n未知\n门禁\n教学楼\n故障\n2025-02-29\n2024-02-29\n2\n777\n离线\n图书馆\n4\n门禁\n离线\n图书馆\n5\n888\n777\n测试,双引号"工单"\n值班员\n待处理\n7\n888\n8\n888\nY\n0\n')
        for v in ['无效菜单编号','1–999999','请从列出','日期无效','匹配 1 台','测试门禁','双引号"工单"']: assert v in out,v
        assert any(r['id']=='777' and r['building']=='图书馆' for r in rows(p,'device.csv'))
        assert not any(r['id']=='888' for r in rows(p,'workorder.csv'))
def clean_and_roundtrip():
    with fixture() as p:
        with (p/'device.csv').open('a',encoding='utf8') as f: f.write('\n'.join(['0,A,门禁,教学楼,正常,2025-01-01','1010,B,机器人,教学楼,故障,2025-01-01','1011,,门禁,教学楼,正常,2025-01-01','1001,重复,门禁,教学楼,正常,2025-01-01'])+'\n')
        with (p/'workorder.csv').open('a',encoding='utf8') as f: f.write('2001,1001,重复,甲,待处理\n3000,9876,坏,甲,待处理\n3001,1001,,甲,待处理\n3002,1002,"含逗号,双""引号",乙,处理中\n')
        out=run(p,'10\n0\n')
        assert 'device.csv：成功 6，丢弃 4' in out and 'workorder.csv：成功 7，丢弃 3' in out
        assert 'device.csv 第 8 行' in out and rows(p,'workorder.csv')[-1]['description']=='含逗号,双"引号'
        assert '设备 6 台 / 工单 7 张' in run(p,report=True)
def alerts_io():
    with fixture() as p:
        run(p,'11\n11\n0\n'); lines=(p/'alert.log').read_text('utf8').splitlines()
        assert len(lines)==8 and all(('故障' in x or '离线' in x) and ' | ' in x for x in lines)
        (p/'device.csv').write_text('错表头\n',encoding='utf8')
        assert '表头' in run(p,report=True,rc=1)
        (p/'device.csv').unlink()
        assert '运行失败' in run(p,report=True,rc=1)
for t in [report_mode,state_changes,validation_crud,clean_and_roundtrip,alerts_io]: check(t)
