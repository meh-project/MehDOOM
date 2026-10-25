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
            fprintf(trace, " %d %u %u", actor_count, actor_hash, actor_check);
            for (int category = 0; category < 3; category++)
            {
                uint32_t hash = 2166136261u, check = 5381u;
                int count = category == 0 ? numsectors : category == 1 ? numlines : numsides;
                for (int i = 0; i < count; i++)
                {
                    int64_t words[7];
                    size_t length;
                    if (category == 0)
                    {
                        sector_t *s = &sectors[i];
                        words[0] = s->floorheight; words[1] = s->ceilingheight;
                        words[2] = s->floorpic; words[3] = s->ceilingpic;
                        words[4] = s->lightlevel; words[5] = s->special; words[6] = s->tag;
                        length = 7;
                    }
                    else if (category == 1)
                    {
                        line_t *l = &lines[i];
                        words[0] = l->flags; words[1] = l->special; words[2] = l->tag;
                        length = 3;
                    }
                    else
                    {
                        side_t *s = &sides[i];
                        words[0] = s->textureoffset; words[1] = s->rowoffset;
                        words[2] = s->toptexture; words[3] = s->bottomtexture;
                        words[4] = s->midtexture; words[5] = s->sector - sectors;
                        length = 6;
                    }
                    for (size_t n = 0; n < length; n++)
                    {
                        uint32_t word = (uint32_t)words[n];
                        hash = (hash ^ word) * 16777619u;
                        check = check * 33u + word;
                    }
                }
                fprintf(trace, " %u %u", hash, check);
            }
            for (int i = 0; i < NUMPOWERS; i++) fprintf(trace, " %d", p->powers[i]);
            for (int i = 0; i < NUMCARDS; i++) fprintf(trace, " %d", p->cards[i]);
            for (int i = 0; i < NUMWEAPONS; i++) fprintf(trace, " %d", p->weaponowned[i]);
            for (int i = 0; i < NUMAMMO; i++) fprintf(trace, " %d", p->maxammo[i]);
            const int64_t player_words[] = {
                p->backpack,
                p->psprites[ps_weapon].state ? p->psprites[ps_weapon].state - states : 0,
                p->psprites[ps_weapon].state ? p->psprites[ps_weapon].tics : 0,
                p->psprites[ps_weapon].sx, p->psprites[ps_weapon].sy,
                p->psprites[ps_flash].state ? p->psprites[ps_flash].state - states : 0,
                p->psprites[ps_flash].state ? p->psprites[ps_flash].tics : 0,
                p->mo->state - states, p->mo->tics, p->mo->reactiontime
            };
            for (size_t i = 0; i < sizeof(player_words) / sizeof(player_words[0]); i++)
                fprintf(trace, " %lld", (long long)player_words[i]);
            uint32_t sector_hash = 2166136261u, sector_check = 5381u;
            for (int sector = 0; sector < numsectors; sector++)
            {
                sector_hash = (sector_hash ^ (uint32_t)sector) * 16777619u;
                sector_check = sector_check * 33u + (uint32_t)sector;
                for (mobj_t *a = sectors[sector].thinglist; a != NULL; a = a->snext)
                {
                    if (a == p->mo || a->type == MT_TELEPORTMAN) continue;
                    const int64_t words[] = {a->type, a->x, a->y, a->z, a->angle, a->state - states, a->tics};
                    for (size_t i = 0; i < sizeof(words) / sizeof(words[0]); i++)
                    {
                        uint32_t word = (uint32_t)words[i];
                        sector_hash = (sector_hash ^ word) * 16777619u;
                        sector_check = sector_check * 33u + word;
                    }
                }
            }
            fprintf(trace, " %u %u", sector_hash, sector_check);
            uint32_t block_hash = 2166136261u, block_check = 5381u;
            for (int cell = 0; cell < bmapwidth * bmapheight; cell++)
            {
                block_hash = (block_hash ^ (uint32_t)cell) * 16777619u;
                block_check = block_check * 33u + (uint32_t)cell;
                for (mobj_t *a = blocklinks[cell]; a != NULL; a = a->bnext)
                {
                    const int64_t words[] = {a->type, a->x, a->y, a->z, a->angle, a->state - states, a->tics};
                    for (size_t i = 0; i < sizeof(words) / sizeof(words[0]); i++)
                    {
                        uint32_t word = (uint32_t)words[i];
                        block_hash = (block_hash ^ word) * 16777619u;
                        block_check = block_check * 33u + word;
                    }
                }
            }
            fprintf(trace, " %u %u", block_hash, block_check);
            fputc('\n', trace);
        }
    }
