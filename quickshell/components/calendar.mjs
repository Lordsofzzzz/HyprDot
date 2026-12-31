export function buildCalendarCells(year, month, todayDate) {
    const first = new Date(year, month, 1).getDay()
    const days = new Date(year, month + 1, 0).getDate()
    const total = Math.ceil((first + days) / 7) * 7
    const isCurrent = !!todayDate && todayDate.getFullYear() === year && todayDate.getMonth() === month
    const todayDay = isCurrent ? todayDate.getDate() : -1
    const out = []
    for (let i = 0; i < total; i++) {
        const d = i - first + 1
        out.push({
            day: (d >= 1 && d <= days) ? d : 0,
            today: isCurrent && d === todayDay,
            weekend: i % 7 === 0 || i % 7 === 6,
        })
    }
    return out
}
