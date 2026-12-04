# UI Loading & Pagination Rules

- **Always show skeleton loaders instead of blocking or waiting**: Never block navigation, clicks, or UI updates while waiting for network data. Navigate or render immediately and display skeleton placeholders matching the target layout (rows, cards, or grids) until data arrives.
- **Paginate large lists**: Load an initial batch (e.g., the first 50 items) on open, and fetch subsequent pages lazily as the user scrolls near the bottom, showing bottom skeleton rows while loading more.
