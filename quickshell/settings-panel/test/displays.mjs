import assert from 'node:assert/strict'
import * as displays from '../displays.mjs'

const pg279q = {name:'DP-1',width:2560,height:1440,availableModes:['2560x1440@59.95Hz','2560x1440@144.00Hz','1024x768@60.00Hz']}
assert.deepEqual(displays.modeChoices(pg279q).map(c=>c.value),['highres@highrr','2560x1440@59.95','2560x1440@144.00','1024x768@60.00'])
assert.equal(displays.modeChoices(pg279q)[2].label,'2560 × 1440 · 144 Hz')
assert.deepEqual(displays.modeChoices({availableModes:[]}).map(c=>c.value),['highres@highrr'])
assert.deepEqual(displays.modeSize('highres@highrr',pg279q),[2560,1440])
assert.deepEqual(displays.modeSize('1024x768@60.00',pg279q),[1024,768])
console.log('ok: modes list Automatic first and drop the Hz suffix')

assert.deepEqual(displays.scaleChoices(2560,1440).map(c=>c.label),['100 %','107 %','125 %','133 %','160 %','167 %','200 %','213 %','250 %','267 %'])
assert.equal(displays.scaleChoices(2560,1440).some(c=>c.value===1.5),false)
assert.equal(displays.scaleChoices(2560,1440)[3].value,160/120)
for (const choice of displays.scaleChoices(1024,768)) {
    const step = Math.round(choice.value * 120)
    assert.equal((1024 * 120) % step,0); assert.equal((768 * 120) % step,0)
}
console.log('ok: scales are 1/120 steps with a whole logical size')

const line = displays.monitorLine('DP-1',{mode:'2560x1440@120.00',position:'auto-left',scale:1.25,transform:0})
assert.equal(line,'hl.monitor({ output = "DP-1", mode = "2560x1440@120.00", position = "auto-left", scale = 1.25, transform = 0 })')
const off = displays.monitorLine('HDMI-A-1',{disabled:true})
assert.equal(off,'hl.monitor({ output = "HDMI-A-1", disabled = true })')
assert.throws(()=>displays.monitorLine('DP-1", disabled = true }) os.execute("x',{disabled:true}),/Invalid display value/)
assert.throws(()=>displays.monitorLine('DP-1',{mode:'a b',position:'auto',scale:1,transform:0}),/Invalid display value/)
console.log('ok: monitor lines have one exact format and never carry injected Lua')

const both = displays.stateFileWith(displays.stateFileWith('','DP-1',line),'HDMI-A-1',off)
assert.ok(both.startsWith(displays.STATE_HEADER))
assert.deepEqual(displays.parseStateFile(both).outputs,{'DP-1':{mode:'2560x1440@120.00',position:'auto-left',scale:1.25,transform:0},'HDMI-A-1':{disabled:true}})
const third = displays.monitorLine('DP-3',{mode:'highres@highrr',position:'auto',scale:160/120,transform:1})
assert.equal(displays.parseStateFile(displays.stateFileWith(both,'DP-3',third)).outputs['DP-3'].scale,160/120)
assert.equal(displays.stateFileWith(displays.stateFileWith(both,'DP-3',third),'DP-3',null),both)
const replaced = displays.stateFileWith(both,'DP-1',displays.monitorLine('DP-1',displays.AUTOMATIC))
assert.equal(replaced.split('\n').filter(l=>l.includes('"DP-1"')).length,1)
assert.equal(displays.stateFileWith(both,'DP-9',null),both)
const hand = displays.STATE_HEADER+'hl.monitor({ output = "DP-1", mode = "preferred", position = "0x0", scale = 1, bitdepth = 10 })\n'
assert.deepEqual([...displays.parseStateFile(hand).handEdited],['DP-1'])
assert.deepEqual(displays.parseStateFile(hand).outputs,{})
assert.deepEqual([...displays.parseStateFile(displays.STATE_HEADER+'hl.monitor({ output = "", mode = "preferred" })\n').handEdited],['*'])
const malformed = displays.STATE_HEADER+'hl.monitor({ output = "DP-1", mode = "2560x1440@120.00", position = "auto", scale = 1..2, transform = 0 })\n'
assert.deepEqual([...displays.parseStateFile(malformed).handEdited],['DP-1'])
const unterminated = '-- hand comment'
assert.equal(displays.stateFileWith(unterminated,'DP-1',line),'-- hand comment\n'+line+'\n')
console.log('ok: the state file keeps one line per output, round-trips exactly and reports hand edits')
assert.deepEqual(displays.modeChoices({availableModes:['2560x1440@144.00Hz','weird-mode']}).map(c=>c.value),['highres@highrr','2560x1440@144.00'])
console.log('ok: unparseable modes are skipped, never fatal')
const twice = displays.stateFileWith('','DP-1',line) + line + '\n'
assert.deepEqual([...displays.parseStateFile(twice).handEdited],['DP-1'])
console.log('ok: two panel lines for one output count as a hand edit')

// The arrangement map: Hyprland's own placement, run on the keywords.
const at = (name,x,y,w,h,extra={}) => ({name,x,y,width:w,height:h,scale:1,transform:0,disabled:false,saved:null,handEdited:false,availableModes:[`${w}x${h}@60.00Hz`],...extra})
const savedAt = position => ({mode:'highres@highrr',position,scale:1,transform:0})
assert.deepEqual(displays.arrange([{name:'a',w:100,h:50,position:'auto'},{name:'b',w:200,h:80,position:'auto-center-left'},{name:'c',w:100,h:20,position:'auto-down'}]),
    {a:{x:0,y:0,w:100,h:50},b:{x:-200,y:-15,w:200,h:80},c:{x:0,y:65,w:100,h:20}})
assert.deepEqual(displays.logicalSize(at('a',0,0,3840,2160,{scale:1.5,transform:1})),{w:1440,h:2560})
assert.deepEqual(displays.logicalSize(at('a',0,0,2560,1440),{mode:'1920x1080@60.00',scale:1}),{w:1920,h:1080})
console.log('ok: the map places displays the way Hyprland does')

const pair = [at('DP-1',0,0,2560,1440),at('HDMI-A-1',2560,0,1920,1080)]
let drop = displays.dropTarget(pair,{},'HDMI-A-1',{x:-1900,y:20})
assert.deepEqual([drop.output,drop.position],['HDMI-A-1','auto-left'])
assert.deepEqual(displays.withPosition(pair,{},drop.output,drop.position),{'HDMI-A-1':{position:'auto-left'}})
drop = displays.dropTarget(pair,{},'HDMI-A-1',{x:300,y:1500})
assert.deepEqual([drop.output,drop.position],['HDMI-A-1','auto-center-down'],'centred under the other one')
// DP-1 is placed first, so nothing is there to be right of: the other display goes left instead.
drop = displays.dropTarget(pair,{},'DP-1',{x:4500,y:0})
assert.deepEqual([drop.output,drop.position],['HDMI-A-1','auto-left'])
assert.equal(displays.relation(drop.layout['DP-1'],drop.layout['HDMI-A-1']),'right of')
drop = displays.dropTarget(pair,{},'HDMI-A-1',{x:2700,y:40})
assert.equal(drop.output,'','dropped back where it was, nothing is staged')
console.log('ok: a drop snaps to the nearest layout one keyword can make')

// hyprctl listed them the other way round from how Hyprland placed them: where they stand tells.
const swapped = [at('DP-1',1920,0,2560,1440),at('HDMI-A-1',0,0,1920,1080)]
drop = displays.dropTarget(swapped,{},'DP-1',{x:-2500,y:0})
assert.deepEqual([drop.output,drop.position],['DP-1','auto-left'])
assert.equal(displays.dropTarget(swapped,{},'HDMI-A-1',{x:0,y:0}).output,'')
const byHand = [at('DP-1',0,0,2560,1440,{handEdited:true}),at('HDMI-A-1',2560,0,1920,1080)]
assert.equal(displays.dropTarget(byHand,{},'DP-1',{x:4500,y:0}).output,'HDMI-A-1','a display edited by hand is never the one changed')
assert.equal(displays.dropTarget([pair[0]],{},'DP-1',{x:9,y:9}),null)
assert.equal(displays.dropTarget([pair[0],at('HDMI-A-1',0,0,1920,1080,{disabled:true})],{},'DP-1',{x:9,y:9}),null)
console.log('ok: the map follows the real order, and leaves hand-edited and lone displays alone')

const staged = {'DP-1':{scale:1.25,position:'auto-up'},'HDMI-A-1':{position:'auto-left'}}
assert.deepEqual(displays.withPosition(pair,staged,'HDMI-A-1','auto-down'),{'DP-1':{scale:1.25},'HDMI-A-1':{position:'auto-down'}},'one staged place at a time; other edits stay')
assert.deepEqual(displays.withPosition(pair,staged,'',''),{'DP-1':{scale:1.25}})
assert.deepEqual(displays.withPosition([at('DP-1',0,0,1,1,{saved:savedAt('auto-left')})],{},'DP-1','auto-left'),{},'the saved place is no edit')
assert.deepEqual(displays.applyRequest(pair[1],{position:'auto-left'}),{op:'displayApply',output:'HDMI-A-1',mode:'highres@highrr',position:'auto-left',scale:1,transform:0})
assert.deepEqual(displays.applyRequest(pair[1],{disabled:true}),{op:'displayApply',output:'HDMI-A-1',disabled:true})
assert.deepEqual(displays.layoutOf(pair,{'DP-1':{scale:2}})['HDMI-A-1'],{x:1280,y:0,w:1920,h:1080},'a staged scale moves its neighbour')
assert.deepEqual(displays.layoutOf(pair,{'HDMI-A-1':{disabled:true}}),{'DP-1':{x:0,y:0,w:2560,h:1440}})
for (const {value} of displays.positions) assert.ok(displays.monitorLine('DP-1',savedAt(value)),value)
console.log('ok: a drop stages one place and is applied as one request')
