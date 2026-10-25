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
            uint32_t actor_hash = 2166136261u, actor_check = 5381u;
            int actor_count = 0;
            for (thinker_t *link = thinkercap.next; link != &thinkercap; link = link->next)
            {
                if (link->function.acp1 != (actionf_p1)P_MobjThinker) continue;
                mobj_t *a = (mobj_t *)link;
                // Meh owns the player separately and keeps teleport markers
                // as immutable map things rather than active actors.
                if (a == p->mo || a->type == MT_TELEPORTMAN) continue;
                const int64_t actor_words[] = {
                    a->type, a->x, a->y, a->z, a->momx, a->momy, a->momz,
                    a->angle, a->floorz, a->ceilingz, a->radius, a->height,
                    (uint32_t)a->flags, a->health, a->state - states, a->tics,
                    a->reactiontime, a->movedir, a->movecount, a->threshold, a->lastlook
                };
                for (size_t n = 0; n < sizeof(actor_words) / sizeof(actor_words[0]); n++)
                {
                    uint32_t word = (uint32_t)actor_words[n];
                    actor_hash = (actor_hash ^ word) * 16777619u;
                    actor_check = actor_check * 33u + word;
                }
                actor_count++;
            }
            fprintf(trace, " %d %u %u\n", actor_count, actor_hash, actor_check);
        }
    }
