/**
 * Shown while a product route is still loading (e.g. it was not prefetched yet).
 * Mirrors the TopBar shell so switching products never looks frozen or flashes.
 */
export default function DemystifierLoading() {
  return (
    <div className="flex flex-col h-screen bg-[#0a0e14]" aria-busy="true">
      <div className="flex items-center h-12 px-4 bg-[#0c1018] border-b border-[#1e2736]">
        <span
          className="text-[13px] font-semibold tracking-wide text-[#7a869a]"
          style={{ fontFamily: "'IBM Plex Mono', monospace" }}
        >
          YUMESORAI
        </span>
      </div>
      <div className="flex-1 flex items-center justify-center">
        <div
          role="status"
          aria-label="Loading"
          className="w-5 h-5 border-2 border-[#45c4b0] border-t-transparent rounded-full animate-spin"
        />
      </div>
    </div>
  );
}
