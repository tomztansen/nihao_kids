(() => {
  const screen = document.getElementById('screen-dialogue');
  const entries = document.querySelectorAll('[data-dialogue-track]');
  const tracks = new Map();
  const names = {
    smp7: ['SMP kelas 7', 'Grade 7', 'Percakapan Mandarin', 'Everyday Mandarin'],
    smp8: ['SMP kelas 8', 'Grade 8', 'Alasan dan perbandingan', 'Reasons and comparisons'],
    smp9: ['SMP kelas 9', 'Grade 9', 'Bacaan dan balasan singkat', 'Reading and short replies'],
  };
  let trackId = 'smp7';
  let requestId = 0;
  const en = () => webLang === 'en';
  const translate = (pair) => pair[en() ? 1 : 0];
  const text = (id, english) => en() ? english : id;

  let track;
  let unit;
  let loadState = 'idle';
  let drillIndex = 0;
  let step = 0;
  let selected = null;
  let score = 0;
  let transcript = false;
  let showPinyin = true;
  let assembled = [];
  let finished = false;
  let saveFailed = false;
  let audio;

  function element(tag, value = '', className = '') {
    const node = document.createElement(tag);
    if (value) node.textContent = value;
    if (className) node.className = className;
    return node;
  }

  function button(label, action, className = 'dialogue-control') {
    const node = element('button', label, className);
    node.type = 'button';
    node.addEventListener('click', action);
    return node;
  }

  function mandarin(hanzi, pinyin, large = false) {
    const line = element('div');
    const chinese = element('p', hanzi, large ? 'dialogue-hanzi display' : 'dialogue-hanzi');
    chinese.lang = 'zh-Hans';
    line.append(chinese);
    if (pinyin) line.append(element('p', pinyin, 'dialogue-meta'));
    return line;
  }

  function stopAudio() {
    audio?.pause();
    audio = undefined;
  }

  function play(reply, status) {
    stopAudio();
    status.textContent = '';
    const clip = new Audio(`../assets/audio/words/${trackId}_${unit.id}_${drillIndex + 1}_${reply ? 'reply' : 'prompt'}.mp3`);
    audio = clip;
    clip.play().catch(() => {
      if (audio === clip) status.textContent = text('Audio belum bisa diputar', 'Audio could not play');
    });
  }

  const progressKey = (item) => `nh_dialogue_best_${trackId}_${item.id}`;

  function close() {
    stopAudio();
    if (unit) {
      unit = undefined;
      finished = false;
      render();
      screen.scrollTop = 0;
      screen.querySelector('h2').focus({preventScroll: true});
    } else {
      showScreen('screen-grades');
      document.getElementById('open-' + trackId).focus();
    }
  }

  async function open(id = trackId) {
    const request = ++requestId;
    stopAudio();
    trackId = id;
    track = tracks.get(id);
    unit = undefined;
    finished = false;
    screen.setAttribute('aria-label', text(names[id][0], names[id][1]));
    showScreen('screen-dialogue');
    if (track) return render();
    loadState = 'loading';
    render();
    try {
      const response = await fetch(`../assets/lessons/${id}.json`);
      if (!response.ok) throw new Error(response.status);
      const data = await response.json();
      tracks.set(id, data);
      if (request !== requestId) return;
      track = data;
      loadState = 'ready';
    } catch (_) {
      if (request !== requestId) return;
      loadState = 'error';
    }
    render();
  }

  function begin(item) {
    unit = item;
    drillIndex = 0;
    step = 0;
    selected = null;
    score = 0;
    transcript = false;
    showPinyin = !track.pinyinOnDemand;
    assembled = [];
    finished = false;
    saveFailed = false;
    renderStep();
  }

  function renderStep() {
    render();
    screen.scrollTop = 0;
    screen.querySelector('h2').focus({preventScroll: true});
  }

  function advance() {
    stopAudio();
    if (step < 2) {
      step++;
    } else if (drillIndex + 1 < unit.drills.length) {
      drillIndex++;
      step = 0;
      transcript = false;
      showPinyin = !track.pinyinOnDemand;
      assembled = [];
    } else {
      try {
        const key = progressKey(unit);
        localStorage.setItem(key, Math.max(score, Number(localStorage.getItem(key))));
        finished = true;
      } catch (_) {
        saveFailed = true;
      }
      return renderStep();
    }
    selected = null;
    renderStep();
  }

  function render() {
    const header = element('header', '', 'dialogue-header');
    const back = button('←', close, 'back-btn');
    back.setAttribute('aria-label', text('Kembali', 'Back'));
    const title = unit ? translate(unit.title) : track ? translate(track.title) : text(names[trackId][0], names[trackId][1]);
    const heading = element('h2', title);
    heading.tabIndex = -1;
    header.append(back, heading);
    screen.classList.toggle('dialogue-practice', Boolean(unit) && !finished);
    screen.replaceChildren(header);

    if (!track) {
      if (loadState === 'error') screen.append(button(text('Muat ulang unit', 'Reload units'), () => open()));
      else screen.append(element('p', text('Memuat unit', 'Loading units'), 'dialogue-meta'));
    } else if (finished) {
      const result = element('div', '', 'dialogue-paper');
      const total = unit.drills.length * 2;
      result.append(element('h3', text('Unit selesai', 'Unit complete')),
        element('p', text(`${score} dari ${total} jawaban benar`, `${score} of ${total} correct`)));
      screen.append(result, button(text('Kembali ke unit', 'Back to units'), close, 'dialogue-control primary'));
    } else if (unit) {
      renderPractice();
    } else {
      renderUnits();
    }
  }

  function renderUnits() {
    const complete = track.units.filter(item => localStorage.getItem(progressKey(item)) !== null).length;
    const banner = element('div', '', 'dialogue-paper');
    banner.append(mandarin('会话', '', true),
      element('p', text(`${complete} dari ${track.units.length} unit dilatih`, `${complete} of ${track.units.length} units practiced`), 'dialogue-meta'));
    const rows = element('div', '', 'dialogue-rows');
    track.units.forEach((item, index) => {
      const record = localStorage.getItem(progressKey(item));
      const row = button('', () => begin(item), 'dialogue-row dialogue-unit');
      const content = element('span', translate(item.title));
      content.append(element('small', translate(item.goal), 'dialogue-meta'));
      row.append(element('span', String(index + 1), 'dialogue-meta'), content,
        element('span', record === null ? '›' : `${record}/${item.drills.length * 2}`, 'dialogue-meta'));
      rows.append(row);
    });
    screen.append(banner, rows);
  }

  function renderPractice() {
    const drill = unit.drills[drillIndex];
    const replying = step === 2;
    const correct = replying ? drill.replyIndex : drill.meaningIndex;
    const labels = en() ? [drill.reading ? 'Read' : 'Listen', 'Understand', 'Reply']
      : [drill.reading ? 'Baca' : track.pinyinOnDemand ? 'Simak' : 'Dengar', 'Pahami', 'Balas'];
    const steps = element('ol', '', 'dialogue-steps');
    labels.forEach((label, index) => {
      const item = element('li', label);
      if (step === index) item.setAttribute('aria-current', 'step');
      steps.append(item);
    });
    const panel = element('div', '', 'dialogue-paper dialogue-prompt');
    const playStatus = element('p', '', 'dialogue-meta dialogue-audio-status');
    playStatus.setAttribute('role', 'status');
    const controls = element('div', '', 'dialogue-actions');
    const sourceAudio = drill.reading ? text('Dengarkan bacaan', 'Listen to the text') : text('Putar dialog', 'Play dialogue');
    controls.append(button(sourceAudio, () => play(false, playStatus)));
    const showHanzi = drill.reading || transcript || replying || selected !== null;
    if (track.pinyinOnDemand && showHanzi) {
      const label = showPinyin ? text('Sembunyikan pinyin', 'Hide pinyin') : text('Tampilkan pinyin', 'Show pinyin');
      const toggle = button(label, () => {
        showPinyin = !showPinyin;
        render();
        screen.querySelector('[data-pinyin]').focus();
      });
      toggle.dataset.pinyin = '';
      controls.append(toggle);
    }
    if (!showHanzi) controls.append(button(text('Tampilkan transkrip', 'Show transcript'), () => {
      transcript = true;
      render();
      const prompt = screen.querySelector('.dialogue-hanzi');
      prompt.tabIndex = -1;
      prompt.focus();
    }));
    panel.append(element('p', translate(drill.scene)));
    if (showHanzi) {
      const prompt = mandarin(drill.hanzi, showPinyin ? drill.pinyin : '', true);
      if (drill.reading) prompt.classList.add('dialogue-passage');
      panel.append(prompt);
    }
    panel.append(controls, playStatus);
    const count = track.pinyinOnDemand ? text('Latihan', 'Exercise') : text('Dialog', 'Dialogue');
    const position = text(`${drillIndex + 1} dari ${unit.drills.length}`, `${drillIndex + 1} of ${unit.drills.length}`);
    screen.append(element('p', count + ' ' + position, 'dialogue-meta'), steps, panel);

    if (step > 0) {
      const composing = replying && Boolean(drill.fragments?.length);
      const question = replying
        ? composing ? text('Susun balasan', 'Build the reply') : text('Pilih balasan dalam Mandarin', 'Choose a reply in Mandarin')
        : drill.question ? translate(drill.question) : text('Apa maksud kalimat tadi?', 'What did you hear?');
      screen.append(element('h3', question));
      if (composing) {
        screen.append(composition(drill, correct));
      } else {
        const options = element('div', '', 'dialogue-rows');
        (replying ? drill.replies : drill.meanings).forEach((item, index) => {
          const choice = button('', () => answer(index, correct), 'dialogue-row');
          if (replying) choice.append(mandarin(item[0], showPinyin ? item[1] : ''));
          else choice.textContent = translate(item);
          choice.disabled = selected !== null;
          choice.classList.toggle('correct', selected !== null && index === correct);
          choice.classList.toggle('incorrect', index === selected && selected !== correct);
          options.append(choice);
        });
        screen.append(options);
      }
      if (selected !== null) {
        const feedback = element('div', '', 'dialogue-paper dialogue-feedback');
        feedback.tabIndex = -1;
        feedback.append(element('h3', selected === correct ? text('Benar', 'Correct') : text('Perhatikan jawabannya', 'Review the answer')),
          element('p', translate(replying ? drill.replyMeaning : drill.meanings[correct])),
          element('p', translate(drill.why)));
        if (composing) {
          const [hanzi, pinyin] = drill.replies[correct];
          feedback.append(mandarin(hanzi, showPinyin ? pinyin : ''));
        }
        if (replying) feedback.append(button(text('Dengarkan balasan', 'Hear the reply'), () => play(true, playStatus)));
        screen.append(feedback);
      }
    }

    if (saveFailed) screen.append(element('p', text('Progres belum tersimpan. Coba lagi.', 'Progress could not be saved. Try again.')));
    const last = replying && drillIndex + 1 === unit.drills.length;
    const label = saveFailed ? text('Coba lagi', 'Retry') : last ? text('Lihat hasil', 'See results')
      : step === 0 ? text('Ke pertanyaan', 'To the question') : text('Lanjut', 'Continue');
    const next = button(label, advance, 'dialogue-control primary');
    next.disabled = step > 0 && selected === null;
    screen.append(next);
  }

  function answer(index, correct) {
    if (selected !== null) return;
    selected = index;
    if (index === correct) score++;
    render();
    screen.querySelector('.dialogue-feedback').focus();
  }

  function composition(drill, correct) {
    const panel = element('div', '', 'dialogue-paper');
    const draft = element('p', '', 'dialogue-hanzi');
    draft.setAttribute('role', 'status');
    const pieces = element('div', '', 'dialogue-actions');
    const actions = element('div', '', 'dialogue-actions');
    const check = button(text('Periksa balasan', 'Check reply'), () => {
      answer(assembled.join('') === drill.replies[correct][0] ? correct : -1, correct);
    });
    const undo = button(text('Hapus bagian terakhir', 'Undo last'), () => {
      const removed = assembled.pop();
      update();
      chips.find(chip => chip.textContent === removed)?.focus();
    });
    const chips = drill.fragments.map(fragment => {
      const chip = button(fragment, () => {
        assembled.push(fragment);
        update();
        (chips.find(piece => !piece.disabled) ?? check).focus();
      });
      chip.lang = 'zh-Hans';
      return chip;
    });
    function update() {
      const value = assembled.join('');
      draft.textContent = value || text('Ketuk bagian kalimat sesuai urutan', 'Tap the phrases in order');
      draft.lang = value ? 'zh-Hans' : webLang;
      chips.forEach(chip => {
        const used = assembled.includes(chip.textContent);
        chip.disabled = selected !== null || used;
        chip.setAttribute('aria-pressed', String(used));
      });
      undo.disabled = assembled.length === 0;
      check.disabled = assembled.length !== chips.length;
    }
    pieces.append(...chips);
    actions.append(undo, check);
    panel.append(element('p', translate(drill.replyMeaning)), draft, pieces);
    if (selected === null) panel.append(actions);
    update();
    return panel;
  }

  entries.forEach(entry => entry.addEventListener('click', () => open(entry.dataset.dialogueTrack)));
  document.addEventListener('nihao:language', () => {
    for (const [id, labels] of Object.entries(names)) {
      document.getElementById(id + '-label').textContent = text(labels[0], labels[1]);
      document.getElementById(id + '-subtitle').textContent = text(labels[2] + ' · 6 unit', labels[3] + ' · 6 units');
    }
    screen.setAttribute('aria-label', text(names[trackId][0], names[trackId][1]));
    if (screen.classList.contains('active')) render();
  });
})();
