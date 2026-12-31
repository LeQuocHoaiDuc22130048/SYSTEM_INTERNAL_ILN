(() => {
    const root = document.documentElement;
    const themeToggle = document.getElementById('theme-toggle');
    const themeLabel = document.getElementById('theme-label');
    const printBtn = document.getElementById('print-btn');
    const progressBar = document.getElementById('reading-progress-bar');
    const toast = document.getElementById('toast');
    const storageKey = 'sil-privacy-theme';

    const applyTheme = (theme) => {
        const isDark = theme === 'dark';
        root.setAttribute('data-theme', isDark ? 'dark' : 'light');
        if (themeToggle) {
            themeToggle.setAttribute('aria-pressed', String(isDark));
        }
        if (themeLabel) {
            themeLabel.textContent = isDark ? 'Giao diện sáng' : 'Giao diện tối';
        }
    };

    const savedTheme = (() => {
        try {
            return window.localStorage.getItem(storageKey);
        } catch (_) {
            return null;
        }
    })();

    const systemPrefersDark = window.matchMedia && window.matchMedia('(prefers-color-scheme: dark)').matches;
    applyTheme(savedTheme || (systemPrefersDark ? 'dark' : 'light'));

    if (themeToggle) {
        themeToggle.addEventListener('click', () => {
            const nextTheme = root.getAttribute('data-theme') === 'dark' ? 'light' : 'dark';
            applyTheme(nextTheme);
            try {
                window.localStorage.setItem(storageKey, nextTheme);
            } catch (_) {
                // Ignore storage restrictions in private browsing
            }
        });
    }

    if (printBtn) {
        printBtn.addEventListener('click', () => window.print());
    }

    let toastTimer = null;
    const showToast = (message) => {
        if (!toast) return;
        toast.textContent = message;
        toast.classList.add('is-visible');
        window.clearTimeout(toastTimer);
        toastTimer = window.setTimeout(() => {
            toast.classList.remove('is-visible');
        }, 2200);
    };

    document.querySelectorAll('.copy-btn').forEach((button) => {
        button.addEventListener('click', async () => {
            const value = button.getAttribute('data-copy');
            if (!value) return;
            try {
                await navigator.clipboard.writeText(value);
                showToast('Đã sao chép: ' + value);
            } catch (_) {
                showToast('Không thể sao chép tự động, vui lòng chọn trực tiếp.');
            }
        });
    });

    const updateProgress = () => {
        if (!progressBar) return;
        const scrollTop = window.scrollY || root.scrollTop;
        const docHeight = root.scrollHeight - window.innerHeight;
        const ratio = docHeight > 0 ? Math.min(100, Math.max(0, (scrollTop / docHeight) * 100)) : 0;
        progressBar.style.width = ratio.toFixed(1) + '%';
    };

    window.addEventListener('scroll', updateProgress, { passive: true });
    window.addEventListener('resize', updateProgress, { passive: true });
    updateProgress();

    const tocLinks = Array.from(document.querySelectorAll('.toc__link'));
    const sections = tocLinks
        .map((link) => document.querySelector(link.getAttribute('href')))
        .filter(Boolean);

    if ('IntersectionObserver' in window && sections.length > 0) {
        const setActive = (id) => {
            tocLinks.forEach((link) => {
                link.classList.toggle('is-active', link.getAttribute('href') === '#' + id);
            });
        };

        const observer = new IntersectionObserver(
            (entries) => {
                const visible = entries
                    .filter((entry) => entry.isIntersecting)
                    .sort((a, b) => a.boundingClientRect.top - b.boundingClientRect.top);
                if (visible.length > 0) {
                    setActive(visible[0].target.id);
                }
            },
            {
                rootMargin: '-20% 0px -65% 0px',
                threshold: 0.01
            }
        );

        sections.forEach((section) => observer.observe(section));
    }
})();
