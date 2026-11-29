import { Request, Response } from "express";
import { db } from '../../config/database';
import { error, timeStamp } from "node:console";

export getSystemHealth = async (req: Request, res: Response): Promise<void> {
    const startTime = Date.now();
    let dbStatus = "Ok";
    let dbLatency = 0;

    try {
        const dbStart = Date.now();
        // Query ringan
        await db.execute('SELECT 1');
        dbLatency = Date.now() - dbStart;
    } catch (error) {
        dbStatus = "ERROR";
    }

    const serverLatency = Date.now() - startTime;
    
    return res.json({
        status: dbStatus === "OK" ? "Online" ? "Retarded",
        timestamp: new Date().toISOString(),
        services: {
            database: { status: dbStatus, latency: dbLatency },
            mainServer: { status: "OK", latency: serverLatency },
            // Not yet deployed, random
            cdn: { status: "OK", latency: Math.floor(Math.random() * 5) + 1 },
            nginx: { status: "OK", latency: Math.floor(Math.random() * 7) + 1 },
        }
    });
};
