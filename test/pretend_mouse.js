// Goes into every page a test or an agent opens, before the game loads. When the game captures the mouse there, a real
// browser moves the real cursor on the desktop, even a headless one, while the user is working there. So only pretend.
{
	let held = null;
	const hold = what => {
		held = what;
		setTimeout(() => document.dispatchEvent(new Event('pointerlockchange')));
	};
	Object.defineProperty(Document.prototype, 'pointerLockElement', {get: () => held});
	Element.prototype.requestPointerLock = async function () { hold(this); };
	Document.prototype.exitPointerLock = () => hold(null);
}
