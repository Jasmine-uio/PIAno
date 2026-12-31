import mido
p=r'D:\workplace\piano_app\tool\video_work2\roco_time.mid'
mid=mido.MidiFile(p)
print('type', mid.type, 'ticks', mid.ticks_per_beat, 'tracks', len(mid.tracks), 'length', mid.length)
for i,tr in enumerate(mid.tracks):
    temps=[]; names=[]
    t=0; notes=0
    for msg in tr:
        t+=msg.time
        if msg.type=='set_tempo': temps.append((t, msg.tempo, round(60e6/msg.tempo,1)))
        if msg.type=='track_name': names.append(msg.name)
        if msg.type=='note_on' and msg.velocity>0: notes+=1
    print('track',i,'name',names[:2],'notes',notes,'tempos',temps[:8], 'last_tick', t)
