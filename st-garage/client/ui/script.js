const garage = document.getElementById('garage');
const list = document.getElementById('vehicles');
const search = document.getElementById('search');
const template = document.getElementById('card');

let vehicles = [];
let recall = false;
let waiting = null; // the vehicleId the server is working on

function send(name, data = {}) {
    return fetch(`https://${GetParentResourceName()}/${name}`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(data)
    });
}

function press(vehicle) {
    waiting = vehicle.vehicleId;
    render();
    send(vehicle.out ? 'recall' : 'takeOut', { vehicleId: vehicle.vehicleId });
}

// Names and plates are always added as text, so they can't contain HTML
function createCard(vehicle) {
    const card = template.content.firstElementChild.cloneNode(true);
    const find = (selector) => card.querySelector(selector);

    card.classList.toggle('out', vehicle.out);
    find('h2').textContent = vehicle.label;
    find('.plate').textContent = vehicle.plate;
    find('.status').textContent = vehicle.out ? 'Ude' : 'Parkeret';
    find('.speed').textContent = vehicle.topSpeed > 0 ? `${vehicle.topSpeed} km/t` : '';

    // Without a picture, for example for an addon vehicle, the icon behind it is shown
    const image = find('img');
    image.onerror = () => image.remove();
    image.src = `https://docs.fivem.net/vehicles/${encodeURIComponent(vehicle.model)}.webp`;

    for (const meter of card.querySelectorAll('[data-meter]')) {
        const value = Math.round(vehicle[meter.dataset.meter]);
        meter.classList.toggle('low', value < 30);
        meter.querySelector('i').style.width = `${value}%`;
        meter.querySelector('.value').textContent = `${value}%`;
    }

    const button = find('.action');
    button.hidden = vehicle.out && !recall;
    button.disabled = waiting !== null;
    button.textContent = waiting === vehicle.vehicleId ? 'Henter…' : vehicle.out ? 'Hent tilbage' : 'Tag ud';
    button.onclick = () => press(vehicle);
    return card;
}

function render() {
    const text = search.value.trim().toLowerCase();
    const matches = vehicles.filter((vehicle) => `${vehicle.label} ${vehicle.plate}`.toLowerCase().includes(text));
    const scroll = list.scrollTop;
    list.replaceChildren(...matches.map(createCard));
    list.scrollTop = scroll;
    document.getElementById('empty').hidden = matches.length > 0;
    document.getElementById('count').textContent = `${vehicles.length} ${vehicles.length === 1 ? 'køretøj' : 'køretøjer'}`;
}

function close() {
    garage.hidden = true;
    send('close');
}

window.addEventListener('message', ({ data }) => {
    if (data.action === 'open') {
        document.getElementById('name').textContent = data.name;
        recall = data.recall;
        search.value = '';
        garage.hidden = false;
    }
    if (data.action === 'open' || data.action === 'update') {
        vehicles = data.vehicles;
        waiting = null;
        render();
    }
    if (data.action === 'close') {
        garage.hidden = true;
    }
});

search.addEventListener('input', render);
document.getElementById('close').addEventListener('click', close);
document.addEventListener('keydown', (event) => {
    if (event.key === 'Escape' && !garage.hidden) {
        close();
    }
});
