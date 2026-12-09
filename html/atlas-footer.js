(() => {
    const footer = document.getElementById('atlas-footer');
    const labels = {
        de: {
            standard: 'Straßenatlas anzeigen',
            atlas: 'Standardkarte anzeigen',
            loading: 'Atlas wird geladen',
            failed: 'Atlas erneut laden',
        },
        en: {
            standard: 'Show street atlas',
            atlas: 'Show standard map',
            loading: 'Loading atlas',
            failed: 'Retry atlas',
        },
    };
    window.addEventListener('message', ({ data }) => {
        if (data?.action !== 'atlasFooter') return;
        const view = data.data;
        footer.hidden = !view;
        if (!view) return;
        const lang = view.language === 'en' ? 'en' : 'de';
        footer.lang = lang;
        footer.dataset.hover = String(view.hover);
        footer.querySelector('span').textContent = labels[lang][view.state];
        footer.querySelector('kbd').textContent = view.key === 'shift' ? '⇧' : view.key;
        for (const prop of ['left', 'top', 'width', 'height']) {
            footer.style[prop] = view[prop] * 100 + '%';
        }
    });
})();
