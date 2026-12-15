"use client";

import {useEffect, useRef, useState} from "react";
import type {PointerEvent} from "react";
import {CatchButton} from "./CatchButton";
import {CatchField} from "./CatchField";
import {CatchStack} from "./CatchStack";
import {CatchText} from "./CatchText";
import styles from "./CatchSignatureInput.module.css";

export interface CatchSignatureInputProps {
  /** How to sign, shown above the pad. */
  instruction: string;
  /** Names the pad and the typed-name field, such as "Or type your full name". */
  typedNameLabel: string;
  clearLabel: string;
  saveLabel: string;
  /** Receives the signature as a PNG: the drawn ink or, with none, the typed name. */
  onSave: (blob: Blob) => Promise<void> | void;
  /** A line under the pad, such as "Signature saved". */
  status?: string;
  disabled?: boolean;
}

/**
 * A signature pad for a web form: draw with a finger, pen or mouse, or type a
 * name instead, then save it as an image. Web only: the app collects no
 * signatures. The ink and the typed name take the theme's ink.
 */
export function CatchSignatureInput({
  clearLabel,
  disabled = false,
  instruction,
  onSave,
  saveLabel,
  status,
  typedNameLabel,
}: CatchSignatureInputProps) {
  const canvasRef = useRef<HTMLCanvasElement>(null);
  const drawingRef = useRef(false);
  const [hasInk, setHasInk] = useState(false);
  const [typedName, setTypedName] = useState("");

  useEffect(() => {
    const canvas = canvasRef.current;
    if (!canvas) return;
    const bounds = canvas.getBoundingClientRect();
    const scale = Math.max(1, window.devicePixelRatio || 1);
    canvas.width = Math.round(bounds.width * scale);
    canvas.height = Math.round(bounds.height * scale);
    const context = canvas.getContext("2d");
    if (!context) return;
    context.scale(scale, scale);
    context.lineCap = "round";
    context.lineJoin = "round";
    context.lineWidth = 2.4;
    context.strokeStyle = getComputedStyle(canvas).color;
  }, []);

  const point = (event: PointerEvent<HTMLCanvasElement>) => {
    const bounds = event.currentTarget.getBoundingClientRect();
    return {x: event.clientX - bounds.left, y: event.clientY - bounds.top};
  };

  const start = (event: PointerEvent<HTMLCanvasElement>) => {
    if (disabled) return;
    event.currentTarget.setPointerCapture(event.pointerId);
    const context = event.currentTarget.getContext("2d");
    const at = point(event);
    context?.beginPath();
    context?.moveTo(at.x, at.y);
    drawingRef.current = true;
  };

  const move = (event: PointerEvent<HTMLCanvasElement>) => {
    if (!drawingRef.current || disabled) return;
    const at = point(event);
    const context = event.currentTarget.getContext("2d");
    context?.lineTo(at.x, at.y);
    context?.stroke();
    setHasInk(true);
  };

  const stop = (event: PointerEvent<HTMLCanvasElement>) => {
    drawingRef.current = false;
    if (event.currentTarget.hasPointerCapture(event.pointerId)) {
      event.currentTarget.releasePointerCapture(event.pointerId);
    }
  };

  const clear = () => {
    const canvas = canvasRef.current;
    canvas?.getContext("2d")?.clearRect(0, 0, canvas.width, canvas.height);
    setHasInk(false);
    setTypedName("");
  };

  const save = async () => {
    const canvas = canvasRef.current;
    if (!canvas) return;
    const name = typedName.trim();
    if (!hasInk && name) {
      const context = canvas.getContext("2d");
      if (context) {
        const style = getComputedStyle(canvas);
        context.font = `italic 36px ${style.fontFamily}`;
        context.fillStyle = style.color;
        context.fillText(name, 18, canvas.getBoundingClientRect().height * 0.6);
      }
    }
    const blob = await new Promise<Blob | null>((resolve) => canvas.toBlob(resolve, "image/png"));
    if (blob) await onSave(blob);
  };

  return (
    <CatchStack gap={12}>
      <CatchText as="p" tone="secondary" variant="body-small">{instruction}</CatchText>
      <canvas
        aria-label={typedNameLabel}
        className={styles.pad}
        data-disabled={disabled || undefined}
        onPointerCancel={stop}
        onPointerDown={start}
        onPointerMove={move}
        onPointerUp={stop}
        ref={canvasRef}
        role="img"
      />
      <CatchField
        inputMode={disabled ? "inactive" : "editable"}
        onChanged={setTypedName}
        recipe="input"
        title={typedNameLabel}
        value={typedName}
      />
      <CatchStack direction="row" gap={8} wrap>
        <CatchButton label={clearLabel} onPressed={disabled ? null : clear} size="md" variant="secondary" />
        <CatchButton
          label={saveLabel}
          onPressed={disabled || (!hasInk && !typedName.trim()) ? null : () => void save()}
          size="md"
        />
      </CatchStack>
      {status ? <CatchText as="p" role="status" tone="secondary" variant="body-small">{status}</CatchText> : null}
    </CatchStack>
  );
}
