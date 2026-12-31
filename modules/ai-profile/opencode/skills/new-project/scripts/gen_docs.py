#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
白熊数字科技 · 报价单 + 开发合同 DOCX 生成器

零依赖：只用 Python 3 标准库（zipfile + xml），DOCX 本质就是 zip + XML。
用法：
    python3 gen_docs.py --file proj.json
    python3 gen_docs.py "$(cat proj.json)"
    cat proj.json | python3 gen_docs.py -

输出：<outdir>/<clientName>_报价单.docx
      <outdir>/<clientName>_开发合同.docx
"""

import argparse
import json
import math
import os
import re
import sys
import zipfile
from datetime import date

# ─────────────────────────────────────────────────────────────
# 极简 DOCX 写入器
# ─────────────────────────────────────────────────────────────

CT = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
<Default Extension="xml" ContentType="application/xml"/>
<Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>
<Override PartName="/word/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/>
<Override PartName="/docProps/core.xml" ContentType="application/vnd.openxmlformats-package.core-properties+xml"/>
</Types>'''

RELS = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>
<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/package/2006/relationships/metadata/core-properties" Target="docProps/core.xml"/>
</Relationships>'''

DOC_RELS = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>
</Relationships>'''


def _style(sid, name, size, bold=False, color=None, before=0, after=120,
           align=None, outline=None, border_bottom=False, indent=None):
    ppr = ['<w:spacing w:before="%d" w:after="%d" w:line="300" w:lineRule="auto"/>' % (before, after)]
    if align:
        ppr.append('<w:jc w:val="%s"/>' % align)
    if outline is not None:
        ppr.append('<w:outlineLvl w:val="%d"/>' % outline)
    if indent:
        ppr.append('<w:ind w:left="%d"/>' % indent)
    if border_bottom:
        ppr.append('<w:pBdr><w:bottom w:val="single" w:sz="6" w:space="1" w:color="D0D7E2"/></w:pBdr>')
    rpr = ['<w:rFonts w:ascii="Calibri" w:hAnsi="Calibri" w:eastAsia="Microsoft YaHei"/>',
           '<w:sz w:val="%d"/><w:szCs w:val="%d"/>' % (size, size)]
    if bold:
        rpr.append('<w:b/><w:bCs/>')
    if color:
        rpr.append('<w:color w:val="%s"/>' % color)
    return ('<w:style w:type="paragraph" w:styleId="%s"><w:name w:val="%s"/>'
            '<w:pPr>%s</w:pPr><w:rPr>%s</w:rPr></w:style>' % (sid, name, ''.join(ppr), ''.join(rpr)))


STYLES = ('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
          '<w:styles xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
          '<w:docDefaults><w:rPrDefault><w:rPr>'
          '<w:rFonts w:ascii="Calibri" w:hAnsi="Calibri" w:eastAsia="Microsoft YaHei"/>'
          '<w:sz w:val="21"/><w:szCs w:val="21"/>'
          '</w:rPr></w:rPrDefault></w:docDefaults>'
          + _style('Normal', 'Normal', 21, after=120)
          + _style('Title', 'Title', 40, bold=True, align='center', before=0, after=200)
          + _style('Heading1', 'heading 1', 30, bold=True, before=320, after=140,
                   outline=0, border_bottom=True)
          + _style('Heading2', 'heading 2', 24, bold=True, before=240, after=110, outline=1)
          + _style('Subtitle', 'Subtitle', 20, color='667085', align='center', after=360)
          + _style('Note', 'Note', 18, color='667085', after=80)
          + '</w:styles>')

CORE = ('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
        '<cp:coreProperties xmlns:cp="http://schemas.openxmlformats.org/package/2006/metadata/core-properties" '
        'xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:dcterms="http://purl.org/dc/terms/" '
        'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">'
        '<dc:title>{title}</dc:title><dc:creator>白熊数字科技</dc:creator>'
        '<cp:lastModifiedBy>白熊数字科技</cp:lastModifiedBy>'
        '<dcterms:created xsi:type="dcterms:W3CDTF">{ts}</dcterms:created>'
        '</cp:coreProperties>')

SECTPR = ('<w:sectPr><w:pgSz w:w="11906" w:h="16838"/>'
          '<w:pgMar w:top="1134" w:right="1134" w:bottom="1134" w:left="1134" '
          'w:header="851" w:footer="992" w:gutter="0"/></w:sectPr>')


def esc(t):
    return (str(t).replace('&', '&amp;').replace('<', '&lt;').replace('>', '&gt;'))


class Docx:
    def __init__(self):
        self.parts = []

    # ── 段落 ──
    def para(self, text='', style='Normal', bold=False, size=None, color=None,
             align=None, space_before=None, space_after=None, indent=None):
        ppr = ['<w:pStyle w:val="%s"/>' % style]
        ppr.append('<w:spacing w:line="300" w:lineRule="auto"%s%s/>' % (
            ' w:before="%d"' % space_before if space_before is not None else '',
            ' w:after="%d"' % space_after if space_after is not None else ''))
        if align:
            ppr.append('<w:jc w:val="%s"/>' % align)
        if indent:
            ppr.append('<w:ind w:left="%d"/>' % indent)
        rpr = []
        if bold:
            rpr.append('<w:b/><w:bCs/>')
        if size:
            rpr.append('<w:sz w:val="%d"/><w:szCs w:val="%d"/>' % (size, size))
        if color:
            rpr.append('<w:color w:val="%s"/>' % color)
        rpr_x = ('<w:rPr>%s</w:rPr>' % ''.join(rpr)) if rpr else ''
        run = ''
        if text != '':
            for i, line in enumerate(str(text).split('\n')):
                if i:
                    run += '<w:r>%s<w:br/></w:r>' % rpr_x
                run += '<w:r>%s<w:t xml:space="preserve">%s</w:t></w:r>' % (rpr_x, esc(line))
        self.parts.append('<w:p><w:pPr>%s</w:pPr>%s</w:p>' % (''.join(ppr), run))

    def title(self, t):
        self.para(t, style='Title')

    def h1(self, t):
        self.para(t, style='Heading1')

    def h2(self, t):
        self.para(t, style='Heading2')

    def gap(self, n=1):
        for _ in range(n):
            self.para('', space_after=0)

    def page_break(self):
        self.parts.append('<w:p><w:r><w:br w:type="page"/></w:r></w:p>')

    # ── 表格 ──
    def table(self, headers, rows, widths=None, header_bg='1F3864', zebra='F4F6FA',
              align_cols=None, font=20):
        n = len(headers) if headers else (len(rows[0]) if rows else 1)
        if not widths:
            widths = [9026 // n] * n
        widths = list(widths) + [9026 // n] * (n - len(widths))
        align_cols = align_cols or {}
        total = sum(widths)

        def cell(text, w, bold=False, bg=None, color=None, align=None, span=None,
                 label=False):
            tcpr = ['<w:tcW w:w="%d" w:type="dxa"/>' % w]
            if span:
                tcpr.append('<w:gridSpan w:val="%d"/>' % span)
            if label and not bg:
                bg, bold = 'EEF1F6', True
            if bg:
                tcpr.append('<w:shd w:val="clear" w:color="auto" w:fill="%s"/>' % bg)
            tcpr.append('<w:vAlign w:val="center"/>')
            rpr = ['<w:sz w:val="%d"/><w:szCs w:val="%d"/>' % (font, font)]
            if bold:
                rpr.append('<w:b/><w:bCs/>')
            if color:
                rpr.append('<w:color w:val="%s"/>' % color)
            rpr_x = ''.join(rpr)
            ppr = ['<w:spacing w:before="40" w:after="40" w:line="260" w:lineRule="auto"/>']
            if align:
                ppr.append('<w:jc w:val="%s"/>' % align)
            lines = str(text if text not in (None, '') else '').split('\n')
            ps = ''.join(
                '<w:p><w:pPr>%s</w:pPr><w:r><w:rPr>%s</w:rPr>'
                '<w:t xml:space="preserve">%s</w:t></w:r></w:p>' % (''.join(ppr), rpr_x, esc(l))
                for l in lines) or '<w:p/>'
            return '<w:tc><w:tcPr>%s</w:tcPr>%s</w:tc>' % (''.join(tcpr), ps)

        borders = ('<w:tblBorders>' + ''.join(
            '<w:%s w:val="single" w:sz="4" w:space="0" w:color="BFC7D4"/>' % s
            for s in ('top', 'left', 'bottom', 'right', 'insideH', 'insideV')) + '</w:tblBorders>')
        xml = ['<w:tbl><w:tblPr><w:tblW w:w="%d" w:type="dxa"/>%s'
               '<w:tblLayout w:type="fixed"/><w:tblCellMar>'
               '<w:top w:w="60" w:type="dxa"/><w:left w:w="100" w:type="dxa"/>'
               '<w:bottom w:w="60" w:type="dxa"/><w:right w:w="100" w:type="dxa"/>'
               '</w:tblCellMar></w:tblPr><w:tblGrid>%s</w:tblGrid>' % (
                   total, borders, ''.join('<w:gridCol w:w="%d"/>' % w for w in widths))]
        if headers:
            xml.append('<w:tr><w:trPr><w:tblHeader/></w:trPr>%s</w:tr>' % ''.join(
                cell(h, widths[i], bold=True, bg=header_bg, color='FFFFFF',
                     align='center') for i, h in enumerate(headers)))
        for ri, row in enumerate(rows):
            bg = zebra if (zebra and ri % 2 == 1) else None
            cells = []
            ci = 0
            for v in row:
                span = label = None
                if isinstance(v, dict):
                    v, span, label = v.get('t', ''), v.get('span'), v.get('label')
                cells.append(cell(v, sum(widths[ci:ci + (span or 1)]), bg=bg,
                                  align=align_cols.get(ci, 'left'),
                                  span=span, label=label))
                ci += (span or 1)
            xml.append('<w:tr>%s</w:tr>' % ''.join(cells))
        xml.append('</w:tbl><w:p><w:pPr><w:spacing w:after="0"/></w:pPr></w:p>')
        self.parts.append(''.join(xml))

    def kv(self, pairs, label_w=2400):
        """两列信息表：标签 + 值。标签列浅底，值列完整边框。"""
        vw = 9026 - label_w
        rows = [[{'t': k, 'label': True}, v] for k, v in pairs]
        self.table(None, rows, widths=[label_w, vw], zebra=None,
                   align_cols={0: 'left'})

    def save(self, path, title='文档'):
        body = ''.join(self.parts) + SECTPR
        doc = ('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
               '<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
               '<w:body>%s</w:body></w:document>' % body)
        ts = date.today().strftime('%Y-%m-%dT00:00:00Z')
        os.makedirs(os.path.dirname(path) or '.', exist_ok=True)
        with zipfile.ZipFile(path, 'w', zipfile.ZIP_DEFLATED) as z:
            z.writestr('[Content_Types].xml', CT)
            z.writestr('_rels/.rels', RELS)
            z.writestr('word/_rels/document.xml.rels', DOC_RELS)
            z.writestr('word/styles.xml', STYLES)
            z.writestr('word/document.xml', doc)
            z.writestr('docProps/core.xml', CORE.format(title=esc(title), ts=ts))
        return path


# ─────────────────────────────────────────────────────────────
# 业务逻辑
# ─────────────────────────────────────────────────────────────

MIN_PRICE = 1999
MIN_DAYS = 13


def x99(n):
    """向上取整到 X99"""
    if n < 100:
        return 99
    return int(math.ceil(n / 100.0)) * 100 - 1


def yuan(n):
    return '¥{:,}'.format(int(n))


def days(n):
    """工时格式化：保留 .5，避免 1.5 天被四舍五入成 2 天"""
    f = float(n or 0)
    return '%g 天' % f


def validate(d):
    errs, warns = [], []
    mods = d.get('modules') or []
    if not mods:
        errs.append('modules 为空')
        return errs, warns

    total = sum(int(m.get('price', 0)) for m in mods)
    declared = int(d.get('modulesTotal') or 0)
    if declared and total != declared:
        warns.append('modulesTotal=%s 与逐行合计 %s 不一致，已采用逐行合计' % (declared, total))
    d['modulesTotal'] = total

    sp = int(d.get('standardPrice') or 0)
    if not sp:
        errs.append('standardPrice 缺失')
    else:
        if sp < total:
            errs.append('standard版 %s < 标价合计 %s，标准版必须 ≥ 标价合计' % (yuan(sp), yuan(total)))
        if sp < MIN_PRICE:
            errs.append('standard版 %s 低于最低报价 %s' % (yuan(sp), yuan(MIN_PRICE)))

    days = int(d.get('deliveryDays') or 0)
    if days and days < MIN_DAYS:
        errs.append('工期 %s 天低于最低 %s 天' % (days, MIN_DAYS))

    if not (d.get('clientLegalName') or '').strip():
        errs.append('clientLegalName（甲方主体全称）为空 —— 合同甲方不能是简称')

    # 占位符扫描：跳过 clientTaxId（统一社会信用代码本身合法含 X 字符）
    scan = {k: v for k, v in d.items() if k != 'clientTaxId'}
    blob = json.dumps(scan, ensure_ascii=False)
    for bad, label in (('XX', 'XX'), ('TODO', 'TODO'), ('待定', '待定'),
                       ('xxx', 'xxx'), ('占位', '占位')):
        if bad in blob:
            errs.append('JSON 含占位符「%s」，严禁进入客户文件' % label)
            break
    if (d.get('clientTaxId') or '').strip() in ('待补充', ''):
        warns.append('clientTaxId 未填（文档中显示「待补充」），交付前需客户补齐')

    for k in ('basicPrice', 'premiumPrice'):
        if not d.get(k):
            warns.append('%s 未填，文档中留空' % k)
    return errs, warns


def payment_rows(standard):
    """返回 [[比例, 金额数字, 节点说明], ...]，金额为数字，由调用方格式化。"""
    a = int(round(standard * 0.5))
    if standard <= 20000:
        return [['50%', a, '合同签订后 1 个工作日内（启动定金）'],
                ['50%', standard - a, '项目上线、甲方验收通过后 1 日内（尾款）']]
    b = int(round(standard * 0.3))
    c = standard - a - b
    return [['50%', a, '合同签订后 1 个工作日内（启动定金）'],
            ['30%', b, '小程序端开发完成、甲方验收通过后 1 日内（开发款）'],
            ['20%', c, '项目上线、甲方验收通过后 1 日内（尾款）']]


def build_quote(d, outdir):
    doc = Docx()
    doc.title('项目报价单')
    doc.para('白熊数字科技 · 定制开发报价', style='Subtitle')

    doc.kv([
        ('项目名称', d.get('projectTitle', '')),
        ('客户名称', d.get('clientName', '')),
        ('所属行业', d.get('industry', '')),
        ('报价日期', d.get('signDate') or date.today().strftime('%Y-%m-%d')),
    ])

    doc.h1('一、功能模块与工时')
    rows = [[i + 1, m.get('name', ''), days(m.get('days')),
             yuan(m.get('price', 0)), m.get('note', '')]
            for i, m in enumerate(d['modules'])]
    rows.append([{'t': '合计', 'span': 2},
                 {'t': days(sum(float(m.get('days') or 0) for m in d['modules']))},
                 {'t': yuan(d['modulesTotal'])}, {'t': ''}])
    doc.table(['序号', '功能模块', '工时', '报价（元）', '备注'], rows,
              widths=[620, 3180, 900, 1400, 2926],
              align_cols={0: 'center', 2: 'center', 3: 'right'})

    doc.h1('二、报价方案')
    doc.table(['方案', '价格（元）', '包含内容'], [
        ['基础版', yuan(d.get('basicPrice') or 0), '核心功能（精简版），满足基础业务闭环'],
        ['标准版 ⭐', yuan(d.get('standardPrice') or 0), '全部核心功能 + 必要增值项（推荐方案）'],
        ['完整版', yuan(d.get('premiumPrice') or 0), '全部功能 + 增值定制项'],
    ], widths=[1400, 1500, 6126], align_cols={0: 'center', 1: 'right'})
    doc.para('注：以上价格已包含 30% 弹性余量（谈判空间与缺陷修复预留），不再另行加收。',
             style='Note')

    doc.h1('三、开发周期')
    doc.table(['阶段', '工作日'], [
        ['需求确认与原型设计', '3'],
        ['UI 设计', '5'],
        ['开发（前后端并行）', '约 %d' % max(0, int(d.get('deliveryDays') or 0) - 13)],
        ['联调测试', '3'],
        ['部署上线', '2'],
        [{'t': '合计', 'span': 1}, {'t': '约 %d 个工作日' % int(d.get('deliveryDays') or 0)}],
    ], widths=[5226, 3800], align_cols={1: 'center'})
    doc.para('注：交付周期自合同生效之日起算，不含甲方需求确认与反馈等待时间。', style='Note')

    doc.h1('四、交付内容与赠品')
    doc.table(['项目', '说明'], [
        ['完整源码交付', '含前端、后端源码及数据库结构脚本'],
        ['免费维护期', '签收后 %d 个月，修复功能缺陷（不含新增需求）'
            % int(d.get('maintenanceMonths') or 3)],
        ['部署上线协助', '协助配置、提交审核，直至审核通过'],
        ['后台操作培训', '远程视频培训 1 次，≤ 1 小时'],
        ['使用文档', '部署文档 + 商家操作说明'],
    ], widths=[2200, 6826])

    doc.h1('五、付款方式')
    doc.table(['比例', '金额（元）', '付款节点'],
              [[p[0], yuan(p[1]), p[2]] for p in payment_rows(int(d.get('standardPrice') or 0))],
              widths=[900, 1600, 6526], align_cols={0: 'center', 1: 'right'})

    doc.h1('六、客户自担费用')
    doc.para('以下费用不含在报价内，由甲方按实际发生另行承担：微信认证费、短信服务费、'
             '云服务器与域名费用、开发者账号费用、网站备案费用、第三方 SaaS 订阅费用。')

    if d.get('features'):
        doc.h1('七、方案包含的核心功能')
        for i, f in enumerate(d['features'], 1):
            doc.para('%d. %s' % (i, f), indent=200, space_after=40)

    doc.gap(2)
    doc.para('报价有效期：自报价日起 30 个自然日。', style='Note')
    doc.para('白熊数字科技', align='right', space_before=200)
    doc.para('日期：%s' % (d.get('signDate') or date.today().strftime('%Y-%m-%d')), align='right')

    p = os.path.join(outdir, '%s_报价单.docx' % d.get('clientName', '项目'))
    return doc.save(p, title='项目报价单 - ' + str(d.get('projectTitle', '')))


def build_contract(d, outdir):
    doc = Docx()
    doc.title('软件开发合同')
    doc.para('合同编号：%s' % d.get('contractNo', '待补充'), style='Subtitle')

    doc.kv([
        ('甲方（委托方）', d.get('clientLegalName', '')),
        ('统一社会信用代码', d.get('clientTaxId', '待补充')),
        ('乙方（开发方）', '白熊数字科技'),
        ('项目名称', d.get('projectTitle', '')),
        ('签订日期', d.get('signDate') or date.today().strftime('%Y-%m-%d')),
        ('工期起算日', d.get('workStartDate', '待补充')),
        ('预计交付日', d.get('deliverDate', '待补充')),
    ])

    clauses = [
        ('第一条  项目内容',
         '乙方根据甲方需求，开发 %s 一套，包含以下功能模块：\n%s\n'
         '模块明细及对应报价见本合同附件《报价单》。'
         % (d.get('projectTitle', ''),
            '\n'.join('%d. %s' % (i, m.get('name', ''))
                      for i, m in enumerate(d['modules'], 1)))),
        ('第二条  合同金额与付款方式',
         '本合同总金额以标准版计，为人民币 %s（大写：%s）。\n'
         '付款节点如下：\n%s\n'
         '甲方应按节点及时付款，每笔款项到账后 %s 个工作日内，乙方开具等额发票。'
         % (yuan(d.get('standardPrice') or 0),
            (d.get('standardPrice') or 0),
            '\n'.join('  - %s %s，%s' % (p[0], yuan(p[1]), p[2])
                      for p in payment_rows(int(d.get('standardPrice') or 0))),
            '5')),
        ('第三条  开发周期',
         '自工期起算日起，预计 %s 个工作日内完成交付。\n'
         '开发周期不含甲方需求确认、素材提供、验收反馈等等待时间；'
         '因甲方未及时确认或提供资料造成的延期，不计入乙方违约。'
         % int(d.get('deliveryDays') or 0)),
        ('第四条  交付物',
         '1. 完整项目源码（前端 + 后端）\n'
         '2. 数据库结构脚本\n'
         '3. 部署文档与商家操作说明\n'
         '4. 协助完成部署上线及审核提交\n\n'
         '源码通过网盘或邮件方式交付，甲方确认收讫后视为交付完成。'),
        ('第五条  免费维护期',
         '自项目验收通过之日起 %s 个月内，乙方免费修复本项目范围内的功能缺陷。\n'
         '免费维护期不含新增功能开发、界面改版、第三方服务对接等超出原需求范围的工作，'
         '该部分需求按 %s 另行计费。'
         % (int(d.get('maintenanceMonths') or 3), '¥500/人天')),
        ('第六条  验收标准',
         '按双方确认的需求清单（PRD）逐项验收。\n'
         '甲方应在收到交付物后 %s 个工作日内完成验收并书面反馈；'
         '逾期未提出书面异议的，视为验收通过。' % '5'),
        ('第七条  需求变更',
         '合同签订后，甲方提出超出需求清单的新增或变更需求，'
         '按 %s 计费，经双方书面确认后开工。\n'
         '未取得书面确认的口头需求，乙方有权不予实施。' % '¥500/人天'),
        ('第八条  知识产权',
         '项目验收通过并结清全部款项后，乙方将本项目完整源码交付甲方，'
         '自交付之日起该项目的著作权及使用权归甲方所有。\n'
         '乙方保留其在本项目中使用的通用技术方案、代码框架与工具的知识产权。'),
        ('第九条  甲方权利与义务',
         '1. 按约定及时支付合同款项\n'
         '2. 指定专人对接，提供准确、完整的需求与素材\n'
         '3. 在乙方提交阶段成果后 %s 个工作日内完成确认或提出修改意见' % '3'),
        ('第十条  乙方权利与义务',
         '1. 按约定质量与周期完成开发\n'
         '2. 对甲方商业数据、经营信息承担保密义务\n'
         '3. 协助项目部署上线与平台审核提交'),
        ('第十一条  违约责任',
         '任何一方违反本合同约定，应向对方承担违约责任。\n'
         '甲方逾期付款的，每逾期一日按未付金额的万分之五支付违约金；'
         '逾期超过 30 日的，乙方有权中止服务。\n'
         '乙方逾期交付的，每逾期一日按合同总额的万分之五支付违约金，'
         '逾期超过 30 日的，甲方有权解除合同。'),
        ('第十二条  争议解决',
         '因本合同产生的争议，双方应友好协商解决；'
         '协商不成的，任何一方均可向乙方所在地有管辖权的人民法院提起诉讼。'),
    ]
    for h, body in clauses:
        doc.h1(h)
        doc.para(body, indent=200)

    doc.gap(2)
    doc.h1('签署')
    doc.gap(3)
    doc.table(['甲方（盖章）', '乙方（盖章）'], [
        ['单位名称：%s' % d.get('clientLegalName', ''), '单位名称：白熊数字科技'],
        ['法定代表人 / 授权代表：____________', '法定代表人 / 授权代表：____________'],
        ['签署日期：%s' % d.get('signDate', ''), '签署日期：%s' % d.get('signDate', '')],
        [{'t': '（盖章）'}, {'t': '（盖章）'}],
    ], widths=[4513, 4513], font=20)

    doc.gap(2)
    doc.para('附件一：《项目报价单》', style='Note')
    doc.para('本合同一式两份，甲乙双方各执一份，具有同等法律效力。', style='Note')

    p = os.path.join(outdir, '%s_开发合同.docx' % d.get('clientName', '项目'))
    return doc.save(p, title='软件开发合同 - ' + str(d.get('projectTitle', '')))


# ─────────────────────────────────────────────────────────────

def main():
    ap = argparse.ArgumentParser(description='生成报价单 + 开发合同 DOCX（零依赖）')
    ap.add_argument('json_arg', nargs='?', help='JSON 字符串（单引号包裹）')
    ap.add_argument('--file', help='JSON 文件路径')
    ap.add_argument('--outdir', default=None, help='输出目录')
    ap.add_argument('--allow-warnings', action='store_true', help='允许带警告继续生成')
    a = ap.parse_args()

    if a.file:
        if not os.path.isfile(a.file):
            sys.exit('ERROR: 找不到 JSON 文件 %s' % a.file)
        raw = open(a.file, encoding='utf-8').read()
    elif a.json_arg:
        raw = a.json_arg
    else:
        raw = sys.stdin.read()
    if not raw.strip():
        sys.exit('ERROR: 未提供 JSON 内容')
    try:
        d = json.loads(raw)
    except json.JSONDecodeError as e:
        sys.exit('ERROR: JSON 解析失败 — %s' % e)

    errs, warns = validate(d)
    for w in warns:
        print('  ⚠️  %s' % w)
    if errs:
        print('\n❌ 自检未通过，已中止（未生成任何文件）：')
        for e in errs:
            print('   - %s' % e)
        sys.exit(1)
    if warns and not a.allow_warnings:
        print('\n（加 --allow-warnings 可忽略警告继续生成）')
        sys.exit(1)

    outdir = a.outdir or os.environ.get('BAIXIONG_OUTDIR') or \
        os.path.expanduser('~/Desktop/白熊数字科技_工作模板/项目文件')
    os.makedirs(outdir, exist_ok=True)

    p1 = build_quote(d, outdir)
    p2 = build_contract(d, outdir)

    print('✅ 生成成功：')
    print('   %s' % p1)
    print('   %s' % p2)
    for p in (p1, p2):
        if not os.path.isfile(p) or os.path.getsize(p) == 0:
            sys.exit('ERROR: 文件未正确写入 %s' % p)
    return 0


if __name__ == '__main__':
    sys.exit(main())
