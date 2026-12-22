
from fastapi import FastAPI, HTTPException
from fastapi.responses import Response
from pydantic import BaseModel
import os, tempfile

# PyTorch 2.6+: allow XTTS checkpoint load (trusted model source)
try:
    import torch
    _orig_load = torch.load
    def _safe_load(*args, **kwargs):
        kwargs.setdefault('weights_only', False)
        return _orig_load(*args, **kwargs)
    torch.load = _safe_load
except Exception:
    pass

# torchaudio>=2.9 may require torchcodec; provide soundfile fallback
try:
    import torchaudio
    import soundfile as sf
    import torch as _torch
    def _load_audio_fallback(filepath, *args, **kwargs):
        data, sr = sf.read(filepath, dtype='float32', always_2d=True)
        waveform = _torch.from_numpy(data.T)
        return waveform, sr
    torchaudio.load = _load_audio_fallback
except Exception:
    pass

app = FastAPI()
_tts = None

SPEAKER_WAV = os.getenv('SPEAKER_WAV', '/app/speaker_grigory.mp3')
SPEAKERS = {
    'grigory': os.getenv('SPEAKER_GRIGORY', '/app/speaker_grigory.mp3'),
    'anna': os.getenv('SPEAKER_ANNA', '/app/speaker_anna.mp3'),
}
MODEL_NAME = os.getenv('TTS_MODEL', 'tts_models/multilingual/multi-dataset/xtts_v2')

class TtsRequest(BaseModel):
    text: str
    language: str = 'ru'
    speaker: str = 'grigory'

def get_tts():
    global _tts
    if _tts is None:
        os.environ.setdefault('COQUI_TOS_AGREED', '1')
        try:
            from TTS.utils.manage import ModelManager
            ModelManager.ask_tos = lambda self, output_path: True
        except Exception:
            pass
        from TTS.api import TTS
        _tts = TTS(MODEL_NAME)
    return _tts

@app.get('/health')
def health():
    return {
        'ok': True,
        'engine': 'xtts',
        'speakerExists': os.path.exists(SPEAKER_WAV),
        'speakers': {k: os.path.exists(v) for k,v in SPEAKERS.items()},
        'model': MODEL_NAME,
    }

@app.post('/tts')
def tts(req: TtsRequest):
    text = (req.text or '').strip()
    if not text:
        raise HTTPException(status_code=400, detail='text required')
    speaker = (req.speaker or 'grigory').lower().strip()
    speaker_wav = SPEAKERS.get(speaker, SPEAKERS.get('grigory', SPEAKER_WAV))
    if not os.path.exists(speaker_wav):
        speaker_wav = SPEAKER_WAV
    if not os.path.exists(speaker_wav):
        raise HTTPException(status_code=400, detail=f'speaker wav not found: {speaker_wav}')
    tts_model = get_tts()
    with tempfile.NamedTemporaryFile(suffix='.wav', delete=False) as f:
        out = f.name
    try:
        tts_model.tts_to_file(text=text, speaker_wav=speaker_wav, language=req.language or 'ru', file_path=out)
        data = open(out, 'rb').read()
        return Response(content=data, media_type='audio/wav')
    finally:
        try: os.remove(out)
        except: pass
