import { createReadStream } from 'node:fs';
import { stat } from 'node:fs/promises';
import { setTimeout as esperar } from 'node:timers/promises';
import { PutObjectCommand, type PutObjectCommandInput, type S3Client } from '@aws-sdk/client-s3';

const ESPERAS_MS = [10_000, 30_000, 60_000];

/** Un 4xx (clave mal cargada, sin permiso) da lo mismo las veces que se pida.
 *  Un 5xx, un 429 o un corte de red, no. */
function esPasajero(err: unknown): boolean {
  const codigo = (err as { $metadata?: { httpStatusCode?: number } })?.$metadata?.httpStatusCode;
  return codigo === undefined || codigo >= 500 || codigo === 429 || codigo === 408;
}

/** Sube un archivo del disco, reintentando si R2 falla de forma pasajera.
 *
 *  El SDK reintenta solo, pero no cuando el cuerpo es un stream: ya lo consumio
 *  y no puede volver a leerlo. El 25/12 un 500 de R2 corto la corrida por eso.
 *  Aca cada intento abre el archivo de nuevo. */
export async function subirArchivo(
  s3: S3Client,
  ruta: string,
  destino: Omit<PutObjectCommandInput, 'Body' | 'ContentLength'>,
  esperas: number[] = ESPERAS_MS,
): Promise<void> {
  const { size } = await stat(ruta);
  for (let i = 0; ; i++) {
    const cuerpo = createReadStream(ruta);
    try {
      await s3.send(new PutObjectCommand({ ...destino, Body: cuerpo, ContentLength: size }));
      return;
    } catch (err) {
      const espera = esperas[i];
      if (espera === undefined || !esPasajero(err)) throw err;
      console.log(`  R2 fallo (${String(err)}), reintento en ${espera / 1000} s`);
      await esperar(espera);
    } finally {
      cuerpo.destroy();
    }
  }
}
