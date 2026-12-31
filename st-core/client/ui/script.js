const HINT = 'Træk for at flytte. Hold Shift for at tage halvdelen. Dobbeltklik for at bruge.';

const element = id => document.getElementById(id);
const inventory = element('inventory');
const grid = element('slots');
const dragged = element('dragged');

let config = { items: {}, slots: 0, maxWeight: 0, key: '' };
let items = {};      // slot -> { name, amount, usable }
let selected = null; // slot number
let drag = null;     // { from, x, y, moved }

function send(action, data = {}) {
    return fetch(`https://${GetParentResourceName()}/${action}`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(data)
    }).then(response => response.json());
}

// Items that were removed from cfg/items.lua only have their name
const getConfig = name => config.items[name] || { label: name, weight: 0 };
const toKilos = grams => (grams / 1000).toLocaleString('da-DK', { maximumFractionDigits: 2 });
const slotAt = target => target instanceof Element ? target.closest('.slot') : null;
const numberOf = slot => Number(slot.dataset.slot);

function fill(target, item, amount) {
    const label = document.createElement('span');
    label.textContent = item ? getConfig(item.name).label : '';
    const count = document.createElement('span');
    count.className = 'amount';
    count.textContent = item && amount > 1 ? amount : '';
    target.replaceChildren(label, count);
}

function drawSlot(number) {
    // More than the config allows, if the number of slots was lowered after they got the item
    while (grid.children.length < number) {
        const slot = document.createElement('div');
        slot.className = 'slot';
        slot.dataset.slot = grid.children.length + 1;
        grid.append(slot);
    }
    const slot = grid.children[number - 1];
    fill(slot, items[number], items[number]?.amount);
    slot.classList.toggle('filled', Boolean(items[number]));
}

function drawWeight() {
    const weight = Object.values(items).reduce((sum, item) => sum + (getConfig(item.name).weight || 0) * item.amount, 0);
    const part = config.maxWeight ? Math.min(weight / config.maxWeight, 1) : 0;
    element('weight').textContent = `${toKilos(weight)} / ${toKilos(config.maxWeight)} kg`;
    element('weight-fill').style.width = `${part * 100}%`;
    element('weight-fill').classList.toggle('heavy', part > .9);
}

function select(number) {
    selected = items[number] ? number : null;
    grid.querySelector('.selected')?.classList.remove('selected');
    if (selected) grid.children[selected - 1].classList.add('selected');

    const item = items[selected];
    const itemConfig = item && getConfig(item.name);
    element('item-label').textContent = item ? itemConfig.label : '';
    element('item-description').textContent = item
        ? [itemConfig.description, `${toKilos((itemConfig.weight || 0) * item.amount)} kg`].filter(Boolean).join(' · ')
        : HINT;
    element('use').disabled = !item?.usable;
}

function update(slots) {
    for (const { slot, name, amount, usable } of slots) {
        if (name) items[slot] = { name, amount, usable };
        else delete items[slot];
        drawSlot(slot);
    }
    drawWeight();
    select(selected);
}

function use(number) {
    if (items[number]?.usable) send('use', { slot: number });
}

function stopDrag() {
    drag = null;
    dragged.hidden = true;
    grid.querySelector('.target')?.classList.remove('target');
}

function close() {
    if (inventory.hidden) return;
    stopDrag();
    inventory.hidden = true;
    send('close');
}

window.addEventListener('message', async ({ data }) => {
    if (data.action === 'open') {
        await ready;
        items = {};
        selected = null;
        grid.replaceChildren();
        for (let number = 1; number <= config.slots; number++) drawSlot(number);
        update(data.slots);
        inventory.hidden = false;
    } else if (data.action === 'update' && !inventory.hidden) {
        update(data.slots);
    }
});

grid.addEventListener('pointerdown', event => {
    const slot = slotAt(event.target);
    if (!slot || event.button !== 0) return;
    select(numberOf(slot));
    if (selected) drag = { from: selected, x: event.clientX, y: event.clientY, moved: false };
});

window.addEventListener('pointermove', event => {
    if (!drag) return;
    const item = items[drag.from];
    if (!item) return stopDrag();
    if (!drag.moved && Math.hypot(event.clientX - drag.x, event.clientY - drag.y) < 6) return;

    drag.moved = true;
    drag.amount = event.shiftKey ? Math.ceil(item.amount / 2) : item.amount;
    fill(dragged, item, drag.amount);
    dragged.style.left = `${event.clientX}px`;
    dragged.style.top = `${event.clientY}px`;
    dragged.hidden = false;
    grid.querySelector('.target')?.classList.remove('target');
    slotAt(event.target)?.classList.add('target');
});

window.addEventListener('pointerup', event => {
    if (!drag) return;
    const { from, moved, amount } = drag;
    const slot = slotAt(event.target);
    stopDrag();
    // The server moves it and sends the changed slots back
    if (moved && slot && numberOf(slot) !== from) {
        send('move', { from, to: numberOf(slot), amount });
    }
});

grid.addEventListener('dblclick', event => {
    const slot = slotAt(event.target);
    if (slot) use(numberOf(slot));
});

element('use').addEventListener('click', () => use(selected));
element('close').addEventListener('click', close);
window.addEventListener('keydown', event => {
    if (event.key === 'Escape' || event.key.toUpperCase() === config.key.toUpperCase()) {
        event.preventDefault();
        if (!event.repeat) close();
    }
});

const ready = send('ready').then(data => { config = data; });
