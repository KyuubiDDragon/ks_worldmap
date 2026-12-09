(() => {
    'use strict';
    const $ = (id) => document.getElementById(id);
    const root = $('worldmap');
    const texts = {
        de: {
            map: 'Karte',
            choose: 'Wie möchtest du dich umsehen?',
            normal: 'Normal',
            normalHint: 'Die gewohnte Straßenkarte',
            threeHint: 'Die Stadt aus einer neuen Perspektive',
            last: 'Zuletzt verwendet',
            close: 'Schließen',
            loading: 'Umgebung wird geladen …',
            places: 'Orte entdecken',
            search: 'Ort suchen …',
            category: 'Kategorie',
            all: 'Alle Orte',
            shop: 'Einkaufen',
            service: 'Einrichtungen',
            home: 'Wohnen',
            activity: 'Freizeit',
            transport: 'Verbindungen',
            location: 'Weitere Orte',
            empty: 'Keine Orte in dieser Auswahl.',
            dismiss: 'Auswahl schließen',
            setWaypoint: 'Wegpunkt setzen',
            north: 'Nach Norden ausrichten',
            zoomIn: 'Vergrößern',
            zoomOut: 'Verkleinern',
            origin: 'Eigene Umgebung',
            reset: 'Ansicht zurücksetzen',
            clearWaypoint: 'Wegpunkt entfernen',
            panHint: 'Ziehen: verschieben',
            rotateHint: 'Rechte Maustaste: drehen',
            zoomHint: 'Mausrad: zoomen',
            pointHint: 'Doppelklick: Wegpunkt',
            saved: 'Wegpunkt gesetzt.',
            failed: 'Aktion derzeit nicht verfügbar.',
        },
        en: {
            map: 'Map',
            choose: 'How would you like to explore?',
            normal: 'Normal',
            normalHint: 'The familiar street map',
            threeHint: 'A new perspective on the city',
            last: 'Last used',
            close: 'Close',
            loading: 'Loading surroundings …',
            places: 'Explore places',
            search: 'Search places …',
            category: 'Category',
            all: 'All places',
            shop: 'Shopping',
            service: 'Services',
            home: 'Homes',
            activity: 'Activities',
            transport: 'Transport',
            location: 'Other places',
            empty: 'No places match your selection.',
            dismiss: 'Clear selection',
            setWaypoint: 'Set waypoint',
            north: 'Face north',
            zoomIn: 'Zoom in',
            zoomOut: 'Zoom out',
            origin: 'Your surroundings',
            reset: 'Reset view',
            clearWaypoint: 'Remove waypoint',
            panHint: 'Drag: pan',
            rotateHint: 'Right mouse: rotate',
            zoomHint: 'Scroll: zoom',
            pointHint: 'Double click: waypoint',
            saved: 'Waypoint set.',
            failed: 'Action currently unavailable.',
        },
    };
    const paths = {
        close: 'M6 6l12 12M18 6L6 18',
        plus: 'M12 5v14M5 12h14',
        minus: 'M5 12h14',
        search: 'M21 21l-5-5M18 10a8 8 0 1 1-16 0 8 8 0 0 1 16 0',
        chevron: 'M6 9l6 6 6-6',
        map: 'M3 5l6-2 6 2 6-2v16l-6 2-6-2-6 2ZM9 3v16M15 5v16',
        location: 'M19 9c0 5-7 12-7 12S5 14 5 9a7 7 0 1 1 14 0ZM14 9a2 2 0 1 1-4 0 2 2 0 0 1 4 0',
        shop: 'M4 10v10h16V10M2 10l3-7h14l3 7ZM9 20v-6h6v6',
        service: 'M9 3h6v6h6v6h-6v6H9v-6H3V9h6Z',
        home: 'M3 11l9-8 9 8M5 10v11h14V10M9 21v-7h6v7',
        activity: 'M12 3l3 6 7 1-5 5 1 7-6-3-6 3 1-7-5-5 7-1Z',
        transport:
            'M5 16V6a3 3 0 0 1 3-3h8a3 3 0 0 1 3 3v10ZM5 10h14M8 16l-3 5M16 16l3 5M8 19h8M8 13h1M15 13h1',
        target: 'M12 2v4M12 18v4M2 12h4M18 12h4M20 12a8 8 0 1 1-16 0 8 8 0 0 1 16 0M14 12a2 2 0 1 1-4 0 2 2 0 0 1 4 0',
        reset: 'M3 10a9 9 0 1 1 1 8M3 3v7h7',
        waypoint: 'M3 10l18-7-7 18-3-8Z',
        unpin: 'M3 3l18 18M8 5h9l-2 6 4 4H9M12 16v6M5 15h2',
    };
    const icon = (name) =>
        `<svg viewBox="0 0 24 24" aria-hidden="true"><path d="${paths[name] || paths.location}"/></svg>`;
    document.querySelectorAll('[data-icon]').forEach((el) => {
        el.innerHTML = icon(el.dataset.icon);
    });
    let language = 'de',
        locations = [],
        visibleIds = new Set(),
        selected = null,
        listSignature = '',
        dragging = null;
    let pendingMove = null,
        moveFrame = null,
        toastTimer = null,
        modePending = false,
        generation = 0;
    const markerNodes = new Map();
    const t = (key) => texts[language][key] || texts.de[key] || key;

    async function post(action, data = {}, quiet = false) {
        const token = generation;
        try {
            const response = await fetch(`https://${GetParentResourceName()}/${action}`, {
                method: 'POST',
                headers: { 'Content-Type': 'application/json' },
                body: JSON.stringify(data),
            });
            const result = await response.json();
            if (!quiet && token === generation && !result.ok) toast(result.message || t('failed'));
            return result;
        } catch {
            if (!quiet && token === generation) toast(t('failed'));
            return { ok: false };
        }
    }

    function toast(value) {
        $('toast').textContent = value;
        $('toast').hidden = false;
        clearTimeout(toastTimer);
        toastTimer = setTimeout(() => {
            $('toast').hidden = true;
        }, 3500);
    }

    function localize() {
        document.documentElement.lang = language;
        document.querySelectorAll('[data-i18n]').forEach((el) => {
            el.textContent = t(el.dataset.i18n);
        });
        document.querySelectorAll('[data-label]').forEach((el) => {
            el.title = el.getAttribute('aria-label') === null ? '' : t(el.dataset.label);
            el.setAttribute('aria-label', t(el.dataset.label));
        });
        document.querySelectorAll('[data-placeholder]').forEach((el) => {
            el.placeholder = t(el.dataset.placeholder);
            el.setAttribute('aria-label', t(el.dataset.placeholder));
        });
    }

    function renderLocations(force = false) {
        const query = $('search').value.trim().toLocaleLowerCase();
        const category = $('category').value;
        const visible = locations.filter(
            (entry) =>
                (category === 'all' || category === entry.category) &&
                entry.label.toLocaleLowerCase().includes(query),
        );
        visibleIds = new Set(visible.map((entry) => entry.id));
        const signature = JSON.stringify([visible, selected, language]);
        if (!force && signature === listSignature) return;
        listSignature = signature;
        const scroll = $('place-list').scrollTop;
        $('place-list').replaceChildren();
        $('place-count').textContent = visible.length;
        $('empty').hidden = visible.length > 0;
        for (const entry of visible) {
            const button = document.createElement('button');
            button.className = 'place';
            button.type = 'button';
            button.dataset.id = entry.id;
            button.setAttribute('aria-pressed', String(selected === entry.id));
            button.style.setProperty('--marker-color', entry.color);
            const symbol = document.createElement('span');
            symbol.className = 'place-icon';
            symbol.innerHTML = icon(entry.category);
            const text = document.createElement('span'),
                name = document.createElement('strong'),
                category = document.createElement('small');
            name.textContent = entry.label;
            category.textContent = t(entry.category);
            text.append(name, category);
            button.append(symbol, text);
            button.addEventListener('click', () => select(entry.id, true));
            $('place-list').append(button);
        }
        $('place-list').scrollTop = scroll;
        for (const [id, node] of markerNodes) {
            if (!visibleIds.has(id)) {
                node.remove();
                markerNodes.delete(id);
            } else node.setAttribute('aria-pressed', String(selected === id));
        }
        const entry = locations.find((entry) => entry.id === selected);
        $('detail').hidden = !entry;
        if (entry) {
            $('place-title').textContent = entry.label;
            $('place-category').textContent = t(entry.category);
        }
    }

    function select(id, focus) {
        selected = id;
        renderLocations(true);
        if (focus) post('location', { id, action: 'focus' });
    }

    function project(data) {
        const onScreen = new Set();
        for (const point of data.positions || []) {
            const entry = locations.find((entry) => entry.id === point.id);
            if (
                !entry ||
                !visibleIds.has(entry.id) ||
                !Number.isFinite(point.x) ||
                !Number.isFinite(point.y)
            )
                continue;
            onScreen.add(entry.id);
            let node = markerNodes.get(entry.id);
            if (!node) {
                node = document.createElement('button');
                node.type = 'button';
                node.className = 'marker';
                node.innerHTML = icon(entry.id === '_waypoint' ? 'waypoint' : entry.category);
                node.dataset.iconKind = entry.category;
                node.dataset.id = entry.id;
                node.addEventListener('click', () => select(entry.id, false));
                $('marker-layer').append(node);
                markerNodes.set(entry.id, node);
            }
            if (node.dataset.iconKind !== entry.category) {
                node.innerHTML = icon(entry.id === '_waypoint' ? 'waypoint' : entry.category);
                node.dataset.iconKind = entry.category;
            }
            node.title = entry.label;
            node.setAttribute('aria-label', entry.label);
            node.setAttribute('aria-pressed', String(selected === entry.id));
            node.style.setProperty('--marker-color', entry.color);
            node.style.left = `${point.x * 100}%`;
            node.style.top = `${point.y * 100}%`;
        }
        for (const [id, node] of markerNodes)
            if (!onScreen.has(id)) {
                node.remove();
                markerNodes.delete(id);
            }
        $('north-arrow').style.transform = `rotate(${Number(data.yaw) || 0}deg)`;
        $('loading').hidden = !data.loading;
    }

    function cancelDrag() {
        dragging = null;
        pendingMove = null;
        if (moveFrame !== null) cancelAnimationFrame(moveFrame);
        moveFrame = null;
        $('map-surface').classList.remove('dragging');
    }
    function close() {
        generation++;
        cancelDrag();
        clearTimeout(toastTimer);
        root.hidden = true;
        $('toast').hidden = true;
        markerNodes.forEach((node) => node.remove());
        markerNodes.clear();
        selected = null;
        locations = [];
        listSignature = '';
        modePending = false;
        document.activeElement?.blur();
    }

    window.addEventListener('message', (event) => {
        const { action, data = {} } = event.data || {};
        if (action === 'open') {
            close();
            language = data.language === 'en' ? 'en' : 'de';
            localize();
            root.hidden = false;
            $('picker').hidden = false;
            $('map-view').hidden = true;
            $('search').value = '';
            $('category').value = 'all';
            document.querySelectorAll('[data-mode]').forEach((el) => {
                el.disabled = false;
            });
            document
                .querySelectorAll('[data-last]')
                .forEach((el) => el.classList.toggle('active', el.dataset.last === data.preferred));
            $('places-toggle').setAttribute('aria-expanded', String(innerWidth > 600));
            document.querySelector('.places').classList.toggle('collapsed', innerWidth <= 600);
            $('picker')
                .querySelector(`[data-mode="${data.preferred === 'normal' ? 'normal' : '3d'}"]`)
                .focus();
        } else if (action === 'close') close();
        else if (!root.hidden && action === 'view') {
            $('picker').hidden = true;
            $('map-view').hidden = false;
            $('loading').hidden = false;
            $('detail').hidden = true;
            document.activeElement?.blur();
        } else if (!root.hidden && action === 'locations') {
            locations = Array.isArray(data.locations) ? data.locations : [];
            if (!locations.some((entry) => entry.id === selected)) selected = null;
            renderLocations();
        } else if (!root.hidden && action === 'projection') project(data);
    });

    document.querySelectorAll('[data-close]').forEach((button) =>
        button.addEventListener('click', () => {
            post('close', {}, true);
            close();
        }),
    );
    document.querySelectorAll('[data-mode]').forEach((button) =>
        button.addEventListener('click', async () => {
            if (modePending) return;
            modePending = true;
            document.querySelectorAll('[data-mode]').forEach((el) => {
                el.disabled = true;
            });
            await post('mode', { mode: button.dataset.mode });
            modePending = false;
            document.querySelectorAll('[data-mode]').forEach((el) => {
                el.disabled = false;
            });
        }),
    );
    document
        .querySelectorAll('[data-control]')
        .forEach((button) =>
            button.addEventListener('click', () =>
                post('control', { action: button.dataset.control }),
            ),
        );
    document
        .querySelectorAll('[data-zoom]')
        .forEach((button) =>
            button.addEventListener('click', () =>
                post('zoom', { delta: Number(button.dataset.zoom) }),
            ),
        );
    $('search').addEventListener('input', () => renderLocations());
    $('category').addEventListener('change', () => renderLocations());
    $('dismiss-detail').addEventListener('click', () => {
        selected = null;
        renderLocations(true);
    });
    $('places-toggle').addEventListener('click', () => {
        const collapsed = document.querySelector('.places').classList.toggle('collapsed');
        $('places-toggle').setAttribute('aria-expanded', String(!collapsed));
    });
    $('set-waypoint').addEventListener('click', async () => {
        if (!selected) return;
        const result = await post('location', { id: selected, action: 'waypoint' });
        if (result.ok && !root.hidden) toast(t('saved'));
    });

    const surface = $('map-surface');
    surface.addEventListener('contextmenu', (event) => event.preventDefault());
    surface.addEventListener('pointerdown', (event) => {
        if (event.button !== 0 && event.button !== 2) return;
        event.preventDefault();
        dragging = { x: event.clientX, y: event.clientY, rotate: event.button === 2 };
        surface.setPointerCapture(event.pointerId);
        surface.classList.add('dragging');
    });
    surface.addEventListener('pointermove', (event) => {
        if (!dragging) return;
        const dx = event.clientX - dragging.x,
            dy = event.clientY - dragging.y;
        dragging.x = event.clientX;
        dragging.y = event.clientY;
        pendingMove ||= { dx: 0, dy: 0, height: innerHeight, rotate: dragging.rotate };
        pendingMove.dx += dx;
        pendingMove.dy += dy;
        if (moveFrame === null)
            moveFrame = requestAnimationFrame(() => {
                moveFrame = null;
                if (pendingMove) {
                    const data = pendingMove;
                    pendingMove = null;
                    post('move', data, true);
                }
            });
    });
    surface.addEventListener('pointerup', () => {
        if (pendingMove) post('move', pendingMove, true);
        cancelDrag();
    });
    surface.addEventListener('pointercancel', cancelDrag);
    surface.addEventListener('lostpointercapture', cancelDrag);
    window.addEventListener('blur', cancelDrag);
    surface.addEventListener(
        'wheel',
        (event) => {
            event.preventDefault();
            post('zoom', { delta: event.deltaY }, true);
        },
        { passive: false },
    );
    surface.addEventListener('dblclick', async (event) => {
        const result = await post('point', {
            x: event.clientX / innerWidth,
            y: event.clientY / innerHeight,
            aspect: innerWidth / innerHeight,
        });
        if (result.ok && !root.hidden) toast(t('saved'));
    });
    document.addEventListener('keydown', (event) => {
        if (root.hidden) return;
        if (event.key === 'Escape') {
            event.preventDefault();
            post('close', {}, true);
            close();
            return;
        }
        if ($('map-view').hidden || event.target.matches('input,select,textarea')) return;
        const movement = {
            ArrowLeft: [35, 0],
            ArrowRight: [-35, 0],
            ArrowUp: [0, 35],
            ArrowDown: [0, -35],
        }[event.key];
        if (movement) {
            event.preventDefault();
            post(
                'move',
                { dx: movement[0], dy: movement[1], height: innerHeight, rotate: event.shiftKey },
                true,
            );
        } else if (event.key === '+' || event.key === '-')
            post('zoom', { delta: event.key === '+' ? -120 : 120 }, true);
    });

    async function ready() {
        const response = await post('ready', {}, true);
        if (!response.ok) setTimeout(ready, 1000);
    }
    ready();
})();
