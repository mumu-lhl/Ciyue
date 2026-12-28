import re,gzip
words=set()
for line in open('hazm/hazm/data/words.dat'):
 w=line.split('\t')[0].replace('‌','').replace('ي','ی').replace('ك','ک')
 if re.fullmatch('[آ-ی]{3,}',w):words.add(w)
for line in open('hazm/hazm/data/verbs.dat'):
 past,present=line.strip().split('#')
 for form in [past+x for x in ('م','ی','','یم','ید','ند','ه','ن')]+[present+x for x in ('م','ی','د','یم','ید','ند')]:
  for p in ['','ن','ب']: words.add(p+form)
words={w for w in words if len(w)>=3 and ' ' not in w}
data=gzip.compress(('\n'.join(sorted(words))).encode(),mtime=0)
print(len(words),len(data))
open('words.gz','wb').write(data)
