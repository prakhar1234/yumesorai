import { useState, useCallback } from 'react';
import type { Screen, ScreenElement } from './PhonePreview';

interface PreviewInteractionState {
  inputValues: Record<string, string>;   // "screenId:index" -> typed text
  searchQuery: Record<string, string>;   // screenId -> search text
  focusedInput: string | null;           // "screenId:index" of focused field
}

const INITIAL_STATE: PreviewInteractionState = {
  inputValues: {},
  searchQuery: {},
  focusedInput: null,
};

export function usePreviewInteraction(allScreens: Screen[]) {
  const [state, setState] = useState<PreviewInteractionState>(INITIAL_STATE);

  const setInputValue = useCallback((key: string, value: string) => {
    setState(prev => ({ ...prev, inputValues: { ...prev.inputValues, [key]: value } }));
  }, []);

  const setSearchQuery = useCallback((screenId: string, query: string) => {
    setState(prev => ({ ...prev, searchQuery: { ...prev.searchQuery, [screenId]: query } }));
  }, []);

  const setFocusedInput = useCallback((key: string | null) => {
    setState(prev => ({ ...prev, focusedInput: key }));
  }, []);

  /** Find the best matching screen for a given element. Prefers explicit navigateTo over text matching. */
  const resolveNavTarget = useCallback((elementOrText: ScreenElement | string | undefined): string | null => {
    if (!elementOrText) return null;

    // If passed a full ScreenElement, check explicit navigateTo first
    if (typeof elementOrText === 'object') {
      if (elementOrText.navigateTo && allScreens.some(s => s.id === elementOrText.navigateTo)) {
        return elementOrText.navigateTo;
      }
      // Fall back to text matching
      const needle = elementOrText.text?.toLowerCase();
      if (!needle) return null;
      return fuzzyMatchScreen(needle);
    }

    // Legacy string path
    const needle = elementOrText.toLowerCase();
    return fuzzyMatchScreen(needle);
  }, [allScreens]);

  function fuzzyMatchScreen(needle: string): string | null {
    let bestId: string | null = null;
    let bestScore = Infinity;

    for (const s of allScreens) {
      const label = s.label.toLowerCase();
      if (label === needle) return s.id;
      if (label.includes(needle)) {
        const score = label.length - needle.length;
        if (score < bestScore) { bestScore = score; bestId = s.id; }
      } else if (needle.includes(label)) {
        const score = needle.length - label.length;
        if (score < bestScore) { bestScore = score; bestId = s.id; }
      }
    }
    return bestId;
  }

  /** Returns a Set of element indices that should be hidden by the current search filter. */
  const getHiddenIndices = useCallback((screenId: string, elements: ScreenElement[]): Set<number> => {
    const query = state.searchQuery[screenId]?.toLowerCase();
    if (!query) return new Set();

    const hidden = new Set<number>();
    for (let i = 0; i < elements.length; i++) {
      const el = elements[i];
      if (el.type !== 'list-item') continue;
      const haystack = `${el.text ?? ''} ${el.subtext ?? ''}`.toLowerCase();
      if (!haystack.includes(query)) {
        hidden.add(i);
      }
    }
    return hidden;
  }, [state.searchQuery]);

  const reset = useCallback(() => {
    setState(INITIAL_STATE);
  }, []);

  return {
    ...state,
    setInputValue,
    setSearchQuery,
    setFocusedInput,
    resolveNavTarget,
    getHiddenIndices,
    reset,
  };
}
