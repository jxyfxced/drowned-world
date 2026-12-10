# Safe text edits for the AIs (keeps a file's CRLF/LF line endings; fails loudly if the text isn't found exactly).
#   import sys; sys.path.insert(0, 'tools'); from ed import edit, rep
#   edit('src/x.luau', lambda s: rep(s, 'old text', 'new text'))
import sys
def edit(p, fn):
    raw=open(p,newline='',encoding='utf-8').read(); crlf='\r\n' in raw; s=raw.replace('\r\n','\n')
    s=fn(s)
    open(p,'w',newline='',encoding='utf-8').write(s.replace('\n','\r\n') if crlf else s)
def rep(s, old, new, count=1):
    assert s.count(old)==count, (old[:60], s.count(old))
    return s.replace(old,new)
