    // Observation only: simulation and command processing remain unchanged.
    if (demoplayback && gamestate == GS_LEVEL)
    {
        const char *trace_path = getenv("MEHDOOM_REFERENCE_TRACE");
        if (trace_path != NULL)
        {
            static FILE *trace;
            extern int prndindex;
            player_t *p = &players[consoleplayer];
            if (trace == NULL)
            {
                trace = fopen(trace_path, "w");
                if (trace == NULL) I_Error("Cannot open reference trace");
            }
            const int64_t values[] = {
                leveltime, p->mo->x, p->mo->y, p->mo->z, p->mo->angle,
                p->mo->momx, p->mo->momy, p->mo->momz, p->mo->floorz, p->mo->ceilingz,
                p->viewz, p->viewheight, p->deltaviewheight, p->bob,
                p->health, p->armorpoints, p->armortype, p->readyweapon + 1,
                p->pendingweapon == wp_nochange ? 0 : p->pendingweapon + 1,
                p->ammo[0], p->ammo[1], p->ammo[2], p->ammo[3], prndindex,
                p->playerstate, p->killcount, p->itemcount, p->secretcount,
                p->bonuscount, p->damagecount, p->refire, p->attackdown, p->usedown, p->extralight
            };
            for (size_t n = 0; n < sizeof(values) / sizeof(values[0]); n++)
                fprintf(trace, "%s%lld", n ? " " : "", (long long)values[n]);
            fputc('\n', trace);
        }
    }
