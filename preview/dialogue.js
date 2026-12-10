(() => {
  const screen = document.getElementById('screen-smp7');
  const entry = document.getElementById('open-smp7');
  const trackId = 'smp7';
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
      entry.focus();
    }
  }

  async function open() {
    showScreen('screen-smp7');
    if (track || loadState === 'loading') return render();
    loadState = 'loading';
    render();
    try {
      const response = await fetch('../assets/lessons/smp7.json');
      if (!response.ok) throw new Error(response.status);
      track = await response.json();
      loadState = 'ready';
    } catch (_) {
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
    const title = unit ? translate(unit.title) : track ? translate(track.title) : text('SMP kelas 7', 'Grade 7');
    const heading = element('h2', title);
    heading.tabIndex = -1;
    header.append(back, heading);
    screen.classList.toggle('dialogue-practice', Boolean(unit) && !finished);
    screen.replaceChildren(header);

    if (!track) {
      if (loadState === 'error') screen.append(button(text('Muat ulang unit', 'Reload units'), open));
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
    const labels = en() ? ['Listen', 'Understand', 'Reply'] : ['Dengar', 'Pahami', 'Balas'];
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
    controls.append(button(text('Putar dialog', 'Play dialogue'), () => play(false, playStatus)));
    const showHanzi = transcript || replying || selected !== null;
    if (!showHanzi) controls.append(button(text('Tampilkan transkrip', 'Show transcript'), () => {
      transcript = true;
      render();
      const prompt = screen.querySelector('.dialogue-hanzi');
      prompt.tabIndex = -1;
      prompt.focus();
    }));
    panel.append(element('p', translate(drill.scene)), controls);
    if (showHanzi) panel.append(mandarin(drill.hanzi, drill.pinyin, true));
    panel.append(playStatus);
    screen.append(element('p', text(`Dialog ${drillIndex + 1} dari ${unit.drills.length}`, `Dialogue ${drillIndex + 1} of ${unit.drills.length}`), 'dialogue-meta'), steps, panel);

    if (step > 0) {
      screen.append(element('h3', replying ? text('Pilih balasan dalam Mandarin', 'Choose a reply in Mandarin') : text('Apa maksud kalimat tadi?', 'What did you hear?')));
      const options = element('div', '', 'dialogue-rows');
      (replying ? drill.replies : drill.meanings).forEach((item, index) => {
        const choice = button('', () => {
          selected = index;
          if (index === correct) score++;
          render();
          screen.querySelector('.dialogue-feedback').focus();
        }, 'dialogue-row');
        if (replying) choice.append(mandarin(...item));
        else choice.textContent = translate(item);
        choice.disabled = selected !== null;
        choice.classList.toggle('correct', selected !== null && index === correct);
        choice.classList.toggle('incorrect', index === selected && selected !== correct);
        options.append(choice);
      });
      screen.append(options);
      if (selected !== null) {
        const feedback = element('div', '', 'dialogue-paper dialogue-feedback');
        feedback.tabIndex = -1;
        feedback.append(element('h3', selected === correct ? text('Benar', 'Correct') : text('Perhatikan jawabannya', 'Review the answer')),
          element('p', translate(replying ? drill.replyMeaning : drill.meanings[correct])),
          element('p', translate(drill.why)));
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

  entry.addEventListener('click', open);
  document.addEventListener('nihao:language', () => {
    document.getElementById('smp7-label').textContent = text('SMP kelas 7', 'Grade 7');
    document.getElementById('smp7-subtitle').textContent = text('Percakapan Mandarin · 6 unit', 'Everyday Mandarin · 6 units');
    screen.setAttribute('aria-label', text('Mandarin SMP kelas 7', 'Mandarin for Grade 7'));
    if (screen.classList.contains('active')) render();
  });
})();
