#!/usr/bin/env python3
"""Render the localized README banners on macOS with Pillow.

Run with: python3 docs/assets/readme/render-heroes.py
"""

from functools import lru_cache
from pathlib import Path
from unicodedata import normalize

from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = Path(__file__).resolve().parent
FONTS = Path('/System/Library/Fonts')
SIZE = (1600, 520)
SCALE = 2
INK, MUTED = '#181C21', '#555E68'

COPY = {
    'en': (
        'A native workspace for Mac', 'Music · Calendar · Files · AI agents',
        'FINCH WORKSPACE', 'NATIVE · PRIVATE · READY',
        ('Music', 'Synced lyrics', 'Playback'),
        ('Calendar', 'Meetings', 'One tap'),
        ('AI agents', 'Local', 'Approvals'),
        'SwiftUI / AppKit  ·  Core data stays on your Mac',
    ),
    'zh-CN': (
        '为 Mac 打造的原生工作台', '音乐 · 日历 · 文件 · AI 代理',
        'Finch 工作台', '原生 · 私密 · 随时待命',
        ('音乐', '同步歌词', '播放控制'),
        ('日历', '视频会议', '一键加入'),
        ('AI 代理', '本机处理', '代理审批'),
        'SwiftUI / AppKit  ·  核心数据保存在你的 Mac 上',
    ),
    'ja': (
        'Mac のためのネイティブ作業環境', '音楽 · カレンダー · ファイル · AI エージェント',
        'Finch ワークスペース', 'ネイティブ · プライベート · すぐ使える',
        ('音楽', '歌詞を同期', '再生操作'),
        ('カレンダー', 'ビデオ会議', 'すぐ参加'),
        ('AI エージェント', 'この Mac で', '承認操作'),
        'SwiftUI / AppKit  ·  主要データは Mac に保存',
    ),
    'ko': (
        'Mac을 위한 네이티브 작업 공간', '음악 · 캘린더 · 파일 · AI 에이전트',
        'Finch 작업 공간', '네이티브 · 개인정보 보호 · 바로 사용',
        ('음악', '가사 동기화', '재생 제어'),
        ('캘린더', '화상 회의', '한 번에 참가'),
        ('AI 에이전트', '이 Mac에서', '요청 승인'),
        'SwiftUI / AppKit  ·  주요 데이터는 Mac에 저장',
    ),
}

FONT_STYLES = {
    'en': (('Avenir Next.ttc', 7), ('Avenir Next.ttc', 2), ('Avenir Next.ttc', 0)),
    'zh-CN': (('Hiragino Sans GB.ttc', 0), ('Hiragino Sans GB.ttc', 2), ('Hiragino Sans GB.ttc', 2)),
    'ja': (('ヒラギノ角ゴシック W3.ttc', 0), ('ヒラギノ角ゴシック W5.ttc', 0), ('ヒラギノ角ゴシック W6.ttc', 0)),
    'ko': (('AppleSDGothicNeo.ttc', 0), ('AppleSDGothicNeo.ttc', 4), ('AppleSDGothicNeo.ttc', 6)),
}


def scaled(*values):
    return tuple(value * SCALE for value in values)


@lru_cache(maxsize=None)
def font(locale, style, size):
    filename, index = FONT_STYLES[locale][style]
    path = FONTS / normalize('NFD', filename)
    return ImageFont.truetype(str(path), size * SCALE, index=index)


def text(draw, locale, value, x, baseline, width, size, style, color, min_size=None):
    minimum = min_size or size
    for current_size in range(size, minimum - 1, -1):
        face = font(locale, style, current_size)
        left, _, right, _ = draw.textbbox((0, 0), value, font=face, anchor='ls')
        if right - min(left, 0) <= width * SCALE:
            draw.text(scaled(x, baseline), value, fill=color, font=face, anchor='ls')
            return
    raise ValueError(f'{locale} text does not fit: {value!r} ({width}px)')


def rect(draw, box, radius, fill, stroke=None):
    draw.rounded_rectangle(scaled(*box), radius * SCALE, fill, stroke, width=SCALE)


def background():
    image = Image.new('RGBA', scaled(*SIZE), '#F7F7F3')
    draw = ImageDraw.Draw(image)
    for x in range(-520, 1600, 18):
        draw.line(scaled(x, 0, x + 520, 520), fill='#ECEDE7', width=1)
    rect(draw, (18, 18, 1582, 502), 22, None, '#C7CBC7')

    icon = Image.open(HERE.parent / 'finch-icon.png').convert('RGBA')
    icon = icon.resize(scaled(330, 330), Image.Resampling.LANCZOS)
    shadow_mask = Image.new('L', image.size)
    shadow_mask.paste(icon.getchannel('A').point(lambda v: round(v * .24)), scaled(71, 105))
    shadow = Image.new('RGBA', image.size, '#31372E')
    shadow.putalpha(shadow_mask.filter(ImageFilter.GaussianBlur(10 * SCALE)))
    image.alpha_composite(shadow)
    image.alpha_composite(icon, scaled(71, 94))

    draw = ImageDraw.Draw(image)
    rect(draw, (426, 250, 1004, 308), 8, '#FFE760')
    rect(draw, (1040, 94, 1514, 188), 47, '#101316')
    draw.ellipse(scaled(1070, 130, 1090, 150), fill='#58DF99')
    for i, color in enumerate(('#3178F4', '#E78A4A', '#9864D5')):
        x = 1040 + i * 160
        rect(draw, (x, 223, x + 154, 379), 16, '#FDFEFA', '#CDD0CB')
        rect(draw, (x + 16, 239, x + 47, 244), 3, color)
    return image


def render(base, locale, localized):
    headline, summary, pill, status, music, calendar, agents, footer = localized
    image = base.copy()
    draw = ImageDraw.Draw(image)
    text(draw, 'en', 'Finch', 425, 225, 575, 125, 2, INK)
    text(draw, locale, headline, 443, 291, 544, 41, 1, INK, 34)
    text(draw, locale, summary, 426, 358, 580, 29, 0, MUTED, 25)
    text(draw, locale, pill, 1110, 137, 364, 25, 2, '#FCFCF8')
    text(draw, locale, status, 1110, 164, 364, 19, 1, '#BCC6CE')
    for i, (label, first, second) in enumerate((music, calendar, agents)):
        x = 1056 + i * 160
        text(draw, locale, label, x, 281, 128, 21, 2, INK, 16)
        text(draw, locale, first, x, 326, 122, 20, 1, MUTED)
        text(draw, locale, second, x, 351, 122, 20, 1, MUTED)
    text(draw, locale, footer, 1040, 427, 474, 19, 1, MUTED)
    image.convert('RGB').resize(SIZE, Image.Resampling.LANCZOS).save(
        HERE / f'hero-{locale}.png', optimize=True,
    )


if __name__ == '__main__':
    base = background()
    for locale, localized in COPY.items():
        render(base, locale, localized)
