%%----------------------------------------------------
%% 角色阵法匹配API接口
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(formation_role_lib).
-export([
    login/1
    ,test_copy_role/2
    ,test_match/2
    ,apply_test_match/3
    ,match/4
    ,to_partner/1
    ,gm_info/1
    ,gm_info_test/1
]).
-include("common.hrl").
-include("role.hrl").
-include("var.hrl").
-include("formation.hrl").
-include("partner.hrl").
-include("formation_role.hrl").
-include("avatar.hrl").
-include("looks.hrl").
-include("item.hrl").
-include("sprite.hrl").
-include("planes.hrl").

%%gm直接上报
gm_info(Role = #role{partner_bag = #partner_bag{partner_list = PartnerList}}) ->
    FormationSys = #formation_sys{pos_info = PosInfo} = formation:get_sys_formation(Role, ?FORMATION_SYS_TYPE_ARENA),
    Partners = [P || P = #partner{id = Id} <- PartnerList, lists:keymember(Id, #formation_pos.id, PosInfo)],
    FormationRole = to_formation_role(Role, FormationSys, Partners),
    case big_world_lib:center_node() == cluster_lib:center_node() of
        true ->
            cluster_lib:cast(center, c_formation_role_mgr, info, [{sync, FormationRole}]);
        _ ->
            cluster_lib:cast(center, c_formation_role_mgr, info, [{sync, FormationRole}]),
            big_world_lib:cast(center, c_formation_role_mgr, info, [{sync, FormationRole}])
    end,
    {ok, Role}.

%%上报测试
gm_info_test(Role = #role{partner_bag = #partner_bag{partner_list = PartnerList}}) ->
    FormationSys = #formation_sys{pos_info = PosInfo} = formation:get_sys_formation(Role, ?FORMATION_SYS_TYPE_ARENA),
    Partners = [P || P = #partner{id = Id} <- PartnerList, lists:keymember(Id, #formation_pos.id, PosInfo)],
    Num_13_Star = ?formation_role_13_start_num,
    case judge_13_star(Partners, 0, Num_13_Star) of
        true ->
            case length(Partners) >= 5 of
                true ->
                    Powers = [Power0 || #partner{power = Power0} <- Partners],
                    AvgPower = lists:sum(Powers) / max(1, length(Powers)),
                    MaxPower = lists:max(Powers),
                    case MaxPower < AvgPower * 1.4 of
                        true ->
                            FormationRole = to_formation_role(Role, FormationSys, Partners),
                            case big_world_lib:center_node() == cluster_lib:center_node() of
                                true ->
                                    cluster_lib:cast(center, c_formation_role_mgr, info, [{sync, FormationRole}]);
                                _ ->
                                    cluster_lib:cast(center, c_formation_role_mgr, info, [{sync, FormationRole}]),
                                    big_world_lib:cast(center, c_formation_role_mgr, info, [{sync, FormationRole}])
                            end,
                            notice:alert(Role, ?T("上报成功")),
                            {ok, Role};
                        _ ->
                            {ok, Role}
                    end;
                _ ->
                    {ok, Role}
            end;
        _ ->
            {ok, Role}
    end.

%% 复制角色数据上报
test_copy_role(_Role, {N, N}) ->
    ok;
test_copy_role(Role = #role{id = {_, SrvId}, partner_bag = PartnerBag = #partner_bag{partner_list = PartnerList}}, {Min, Max}) ->
    Power = util:rand(50000, 2000000),
    AvgPower = round(Power / 5),
    #formation_sys{pos_info = PosInfo} = formation:get_sys_formation(Role, ?FORMATION_SYS_TYPE_ARENA),
    Partners = [P#partner{power = AvgPower} || P = #partner{id = Id} <- PartnerList, lists:keymember(Id, #formation_pos.id, PosInfo)],
    login(Role#role{id = {Min, SrvId}, max_power = Power, zone_id = Min div 200, m_var = #m_var{}, partner_bag = PartnerBag#partner_bag{partner_list = Partners}}),
    test_copy_role(Role, {Min + 1, Max}).

%% @doc 匹配测试
test_match(_Role, 0) ->
    ok;
test_match(_Role, {0, _}) ->
    ok;
test_match(Role, {N, []}) ->
    test_match(Role, N);
test_match(Role, {N, Powers = [{_, _} | _]}) ->
    test_match(Role, {N, [Powers]});
test_match(Role, {N, Powers}) ->
    match(Role, Powers, [], {?MODULE, apply_test_match, [Powers]}),
    test_match(Role, {N - 1, Powers});
test_match(Role = #role{}, N) ->
    Power = util:rand(200000, 2000000),
    Powers = [[{Power * 0.8, Power * 1.2}] || _ <- lists:seq(1, util:rand(1,3))],
    match(Role, Powers, [], {?MODULE, apply_test_match, [Powers]}),
    test_match(Role, N - 1).

apply_test_match(_Role, [], _A) ->
    ok;
apply_test_match(Role, [Ret = false | T], [Powers | T2]) ->
    ?DEBUG("ret=~w", [Ret]),
    Msg = util:fbin(?T("匹配战力:~w 英雄池匹配结果:~w "), [Powers, Ret]),
    sys_conn:pack_send(10399, {?true, unicode:characters_to_binary(Msg)}),
    apply_test_match(Role, T, T2);
apply_test_match(Role, [Ret = #formation_role{power = Power, id = {Rid,SrvId}, name = Name, partners = PL} | T], [Powers | T2]) ->
    [to_partner(P) || P <- PL],
    PInfo = [{Bid,{star,Star},{lev,Lev}, {power,Power0}} || #formation_partner{bid = Bid, star = Star, lev = Lev, power = Power0} <- PL],
    Msg = util:fbin(?T("匹配战力:~w 英雄池匹配结果:~w:~s:~ts power=>~w partners=~w"), [Powers, Rid, SrvId, Name, Power, PInfo]),
    ?DEBUG(Msg),
    sys_conn:pack_send(10399, {?true, unicode:characters_to_binary(Msg)}),
    apply_test_match(Role, T, T2).

%% @doc 登录处理
-spec login(#role{}) -> ok | {ok, #role{}}.
login(Role = #role{partner_bag = #partner_bag{partner_list = PartnerList}, lev = Lev}) when Lev >= 30 ->
    Now = date:unixtime(),
    LastTime = var:get_var(Role, other, ?var_other_formation_role_push, 0),
    case Now > LastTime + 86800 of
        true ->
            FormationSys = #formation_sys{pos_info = PosInfo} = formation:get_sys_formation(Role, ?FORMATION_SYS_TYPE_ARENA),
            Partners = [P || P = #partner{id = Id} <- PartnerList, lists:keymember(Id, #formation_pos.id, PosInfo)],
            Num_13_Star = ?formation_role_13_start_num,
            case judge_13_star(Partners, 0, Num_13_Star) of
                true ->
                    case length(Partners) >= 5 of
                        true ->
                            Powers = [Power0 || #partner{power = Power0} <- Partners],
                            AvgPower = lists:sum(Powers) / max(1, length(Powers)),
                            MaxPower = lists:max(Powers),
                            case MaxPower < AvgPower * 1.4 of
                                true ->
                                    NRole = var:set_var(Role, other, ?var_other_formation_role_push, Now),
                                    FormationRole = to_formation_role(Role, FormationSys, Partners),
                                    case big_world_lib:center_node() == cluster_lib:center_node() of
                                        true ->
                                            cluster_lib:cast(center, c_formation_role_mgr, info, [{sync, FormationRole}]);
                                        _ ->
                                            cluster_lib:cast(center, c_formation_role_mgr, info, [{sync, FormationRole}]),
                                            big_world_lib:cast(center, c_formation_role_mgr, info, [{sync, FormationRole}])
                                    end,
                                    {ok, NRole};
                                _ ->
                                    {ok, Role}
                            end;
                        _ ->
                            {ok, Role}
                    end;
                _ ->
                    {ok, Role}
            end;
        _ ->
            {ok, Role}
    end;
login(Role) ->
    {ok, Role}.

%% @doc 匹配处理 
%% role:apply(RoleId, {M, F, [Ret | A]})  Ret = [false | #formation_role{}]
%% apply(M, F, [MgrPid, Ret | A])  Ret = [false | #formation_role{}]
-spec match(#role{}, list(), list(), {atom(), atom(), list}) -> ok.
match(_Role = #role{id = RoleId, zone_id = ZoneId, lev = Lev}, Powers0, ExcludeRoleIds, {M, F, A}) ->
    Powers = [[{MinPower, MaxPower} || {MinPower, MaxPower} <- Powers1] || Powers1 <- Powers0],
    case [1 || I <- Powers, I =:= []] of 
        [_ | _] ->
            ?ERR("powers_err:~w", [Powers0]);
        _ ->
            ?DEBUG("match power=~w   func=~w", [Powers0, {M, F, A}]),
            WorldLev = max(1, world_lev:get_world_lev()),
            {MinVal, MaxVal} = planes_data:get_guard_match(WorldLev),
            Match = #{
              role_id => RoleId
              ,back_pid => {role, self()}
              ,min_zone => max(1, ZoneId - MinVal)
              ,max_zone => ZoneId + MaxVal
              ,powers => Powers 
              ,match_num => length(Powers)
              ,exclude_roleids => ExcludeRoleIds
              ,func => {M, F, A}
              ,lev => Lev
              ,min_lev => max(1, Lev - ?planes_lev_battle_min)
              ,max_lev => Lev + ?planes_lev_battle_max
             },
            formation_role_match_mgr:info(RoleId, {match, Match}) 
    end;
match({MgrPid, RoleId, Lev, MinLev, MaxLev}, Powers0, ExcludeRoleIds, {M, F, A}) ->
    Powers = [[{MinPower, MaxPower} || {MinPower, MaxPower} <- Powers1] || Powers1 <- Powers0],
    case [1 || I <- Powers, I =:= []] of 
        [_ | _] ->
            ?ERR("powers_err:~w", [Powers0]);
        _ ->
            ?DEBUG("match power=~w lev=~w func=~w", [Powers0, Lev, {M, F, A}]),
            WorldLev = max(1, world_lev:get_world_lev()),
            {MinVal, MaxVal} = planes_data:get_guard_match(WorldLev),
            ZoneId = sys_env:get(zone_id),
            Match = #{
              role_id => RoleId
              ,back_pid => {mgr, MgrPid}
              ,min_zone => max(1, ZoneId - MinVal)
              ,max_zone => ZoneId + MaxVal
              ,powers => Powers 
              ,match_num => length(Powers)
              ,exclude_roleids => ExcludeRoleIds
              ,func => {M, F, A}
              ,lev => Lev
              ,min_lev => MinLev
              ,max_lev => MaxLev
             },
            formation_role_match_mgr:info(RoleId, {match, Match}) 
    end.

%% 数据格式转换处理
to_formation_role(Role = #role{id = RoleId, name = Name, lev = Lev, sex = Sex, max_power = MaxPower, face_id = FaceId, m_avatar = #m_avatar{used = AvatarBaseId}, m_look = #m_look{use_id = LookId}, m_sprite_tree = #m_sprite_tree{lev = SpriteLev, break_lev = SpriteBreakLev, sprites = Sprites, all_attr = SpritesAttr}}, #formation_sys{type = FormationType, pos_info = PosInfo, hallows_id = HallowsId}, Partners) ->
    {HallowsId, HallowsLev, HallowsSkillLev, HallowsLookId, HallowsLookIds, HallowsLucky, HallowsSeal} = hallows_lib:get_hallows_info2(Role, HallowsId),
    HallowsRefine = hallows_lib:get_hallows_refine(Role, HallowsId),
    Power = lists:sum([Power0 || #partner{power = Power0} <- Partners]),
    {_, FaceFile, FaceUpdateTime} = role_face:face_info(Role),
    Ext = util:if_true(FaceUpdateTime > 0, [{?formation_role_ext_face_update_time, FaceUpdateTime}], []),
    #formation_role{
       id = RoleId
       ,name = Name
       ,lev = Lev
       ,sex = Sex
       ,power = Power
       ,max_power = MaxPower
       ,face_id = FaceId
       ,face_file = FaceFile
       ,avatar_bid = AvatarBaseId
       ,look_id = LookId
       ,formation_type = FormationType
       ,formation_lev = 1
       ,hallows_id = HallowsId
       ,hallows_lev = HallowsLev
       ,hallows_skill_lev = HallowsSkillLev
       ,hallows_look_id = HallowsLookId
       ,hallows_all_look_ids = HallowsLookIds
       ,hallows_lucky = HallowsLucky
       ,hallows_seal = HallowsSeal
       ,hallows_refine = HallowsRefine
       ,sprite_lev = SpriteLev
       ,sprite_break_lev = SpriteBreakLev
       ,sprites = Sprites
       ,zone_id = Role#role.zone_id
       ,reg_time = Role#role.reg_time
       ,time = date:unixtime()
       ,partners = [to_formation_partner(P, PosInfo) || P <- Partners]
       ,ext = Ext
    }.

to_formation_partner(P = #partner{id = Id, resonate_lev = ResonateLev}, PosInfo) ->
    #formation_pos{pos = Pos} = lists:keyfind(Id, #formation_pos.id, PosInfo),
    Ext = util:if_true(ResonateLev > 0, [{?formation_partner_ext_resonate_lev, ResonateLev}], []),
    #formation_partner{
       id = P#partner.id
       ,pos = Pos
       ,bid = P#partner.bid
       ,lev = P#partner.lev
       ,star = P#partner.star
       ,break_lev = P#partner.break_lev
       ,power = P#partner.power
       ,use_skin = P#partner.use_skin
       ,break_skills = P#partner.break_skills
       ,set_skills = P#partner.set_skills
       ,skills = P#partner.skills
       ,dower_skill = P#partner.dower_skill
       ,all_attr = P#partner.all_attr
       ,base_attr = P#partner.base_attr
       ,eqm = [ItemBid || #item{base_id = ItemBid} <- P#partner.eqm]
       ,artifacts = [{ItemBid, Attr, Extra} || {_, #item{base_id = ItemBid, attr = Attr, extra = Extra}} <- P#partner.artifacts]
       ,holy_eqm = [{ItemBid, MainAttr} || #item{base_id = ItemBid, main_attr = MainAttr} <- P#partner.holy_eqm]
       ,ext = Ext
      }.

to_partner(FP = #formation_partner{bid = Bid, ext = Ext}) ->
    #partner_base_data{name = Name, camp_type = CampType, type = PartnerType, rare_type = RareType} = partner_data:get_base(Bid),
    ResonateLev1 =
    case lists:keyfind(?formation_partner_ext_resonate_lev, 1, Ext) of
        {?formation_partner_ext_resonate_lev, ResonateLev} ->
            ResonateLev;
        _ ->
            0
    end,
    #partner{
       id = FP#formation_partner.id
       ,name = Name
       ,camp_type = CampType
       ,type = PartnerType
       ,rare_type = RareType
       ,bid = FP#formation_partner.bid
       ,lev = FP#formation_partner.lev
       ,star = FP#formation_partner.star
       ,break_lev = FP#formation_partner.break_lev
       ,power = FP#formation_partner.power
       ,use_skin = FP#formation_partner.use_skin
       ,break_skills = FP#formation_partner.break_skills
       ,set_skills = FP#formation_partner.set_skills
       ,skills = FP#formation_partner.skills
       ,dower_skill = FP#formation_partner.dower_skill
       ,all_attr = FP#formation_partner.all_attr
       ,base_attr = FP#formation_partner.base_attr
       ,eqm = to_items(eqm, FP#formation_partner.eqm)
       ,holy_eqm = to_items(holy_eqm, FP#formation_partner.holy_eqm)
       ,artifacts = to_items(artifacts, FP#formation_partner.artifacts)
       ,resonate_lev = ResonateLev1
    }.

to_items(Flag, L) -> 
    to_items(Flag, 1, L, []).
to_items(_Flag, _N, [], Items) ->
    Items;
to_items(Flag, N, [I | T], Items) ->
    case to_item(Flag, N, I) of
        false ->
            to_items(Flag, N + 1, T, Items);
        ReturnItem ->
            to_items(Flag, N + 1, T, [ReturnItem | Items])
    end.
to_item(artifacts, N, {BaseId, Attr, Extra}) ->
    {ok, [Item]} = item:make(BaseId, 1, 1),
    {N, Item#item{attr = Attr, extra = Extra}};
to_item(holy_eqm, _N, {BaseId, MainAttr}) ->
    case item:make(BaseId, 1, 1) of
        {ok, [Item]} ->
            Item#item{main_attr = MainAttr};
        _ ->
            false
    end;
to_item(eqm, _N, BaseId) ->
    {ok, [Item]} = item:make(BaseId, 1, 1),
    Item.

%%判断13星数量
judge_13_star(_, Time, MaxTime) when Time > MaxTime ->
    false;
judge_13_star([], _Time, _MaxTime) ->
    true;
judge_13_star([#partner{star = Star} | Rest], Time, MaxTime) when Star >= 13 ->
    judge_13_star(Rest, Time + 1, MaxTime);
judge_13_star([#partner{}| Rest], Time, MaxTime) ->
    judge_13_star(Rest, Time, MaxTime);
judge_13_star(_Rest, _Time, _MaxTime) ->
    false.
