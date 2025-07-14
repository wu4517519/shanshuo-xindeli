%%----------------------------------------------------
% 
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(t).
-compile(export_all).
-include("common.hrl").
-include("rank.hrl").
-include("partner.hrl").
-include("skill.hrl").
-include("role.hrl").
-include("unit.hrl").
-include("dungeon.hrl").
-include("link.hrl").
-include_lib("stdlib/include/ms_transform.hrl").
-include("arena_elite.hrl").
-include("holy_eqm.hrl").
-include("log.hrl").
-include("holiday.hrl").
-include("role_query.hrl").
-include("item.hrl").

match_bak(_Role, MatchList1, _) ->
    ?INFO("==== ~w", [MatchList1]),
    ok.

partners(N) ->
    case ets:match(role_id_index, #id_index{id = '$1', _='_'}, N) of
        {RoleIds, _} ->
            do_partners_roleids(RoleIds, #{});
        _ -> ok 
    end.
do_partners_roleids([], _Ext) ->
    ok;
do_partners_roleids([[{Rid,SrvId}] | T], Ext) ->
    case gm_tools:info({Rid,SrvId}, partner_bag, 0) of 
        {_,_, #partner_bag{partner_list = ParnterList}} ->
            NewExt = do_partners(util:keys_sort([#partner.power], ParnterList), Ext),
            do_partners_roleids(T, NewExt);
        _ -> do_partners_roleids(T, Ext)
    end.
do_partners([], Ext) ->
    Ext;
do_partners([#partner{bid = Bid, name = Name, power = Power, lev = Lev, star = Star, break_lev = BreakLev, all_attr = AllAttr, break_skills = BreakSkills, set_skills = SetSkills, hidden_skills = HiddenSkills, type = Type, eqm = Eqm, artifacts = Artifacts, holy_eqm = HolyEqm} | T], Ext) ->
    Bids = [10501,10502,10504,10510,10511,10512,
20501,20504,20505,20507,20508,20509,20510,20511,
30501,30502,30504,30506,30507,30508,30509,30510,30511,
40502,40503,40504,40506,40507,40508,40509,40510,
50502,50503,50504,50505,50507,50508,50509,50510],
    case lists:member(Bid, Bids) of 
        true when Lev > 50 andalso Star >= 5 ->
            case maps:get({Bid,Star}, Ext, undefined) of
                undefined ->
                    #partner_base_data{break_id = BreakId} = partner_data:get_base(Bid),
                    SkillNum = partner_data:get_skill_num({Type, BreakId, BreakLev}),
                    Skills = partner_data:get_skills({Bid, Star}),
                    Skills = [{SkillM, SkillId} || {SkillM, SkillId} <- Skills, SkillM =< SkillNum],
                    AttrL = [{AttrName, AttrVal} || {AttrName,AttrVal} <- attr_data:attr2atom_kv(AllAttr), AttrVal > 0],
                    EqmInfo = [ItemBid || #item{base_id = ItemBid} <- Eqm],
                    HolyEqmInfo = [{ItemBid, MainAttr} || #item{base_id = ItemBid, main_attr = MainAttr} <- HolyEqm],
                    ArtifactsInfo = [{ItemBid, Attr, Extra} || {_, #item{base_id = ItemBid, attr = Attr, extra = Extra}} <- Artifacts],
                    ?P("bid=~w power=~w name=~ts lev=~w star=~w break_lev=~w break_skills=~w set_skills=~w hidden_skills=~w skills=~w attr=~w eqm=~w holy_eqm=~w artifacts=~w ~n", [Bid, Power, Name, Lev, Star, BreakLev, BreakSkills, SetSkills, HiddenSkills, Skills, AttrL, EqmInfo, HolyEqmInfo, ArtifactsInfo]),
                    do_partners(T, Ext#{{Bid, Star} => 1});
                _->
                    do_partners(T, Ext) 
            end;
        _ ->
            do_partners(T, Ext) 
    end.


print() ->
    ?P("open_day=~w, world_lev=~w", [game_lib:server_open_time(day), world_lev:get_world_lev()]).

print_arena_elite(0) ->
    do_print_arena_elite(ets:tab2list(arena_elite_role)),
    ok;
print_arena_elite(21) ->
    ok;
print_arena_elite(N) ->
    ?P("============~w=====start=~n", [N]),
    do_print_arena_elite(ets:tab2list(c_arena_elite_mgr:tab(N))),
    ?P("============~w=====end===~n", [N]),
    print_arena_elite(N + 1).
do_print_arena_elite(L) ->
    SortL = lists:keysort(#c_e_role.match_power, L),
    [do_print_arena_elite_r(R) || R <- SortL].
do_print_arena_elite_r(#c_e_role{id = {Rid, SrvId}, name = Name, match_power = MatchPower, elite_lev = EliteLev, lev = Lev, power = Power, score = Score}) ->
    ?P("~w,~s,~ts lev=~w, score=~w power=~w elite_lev=~w match_power=~w~n", [Rid,SrvId,Name,Lev, Score, Power, EliteLev, MatchPower]).

ets(N) ->
    case ets:info(oracle_test) of
        undefined ->
            ets:new(test_r, [set, named_table, public, {keypos, #rank_rc.rid}]);
        _ -> ets:delete_all_objects(test_r)
    end,
    [ets:insert(test_r, #rank_rc{rid = I}) || I <- lists:seq(101, 10000)],
    [ets:insert(test_r, #rank_rc{rid = I, idx = I}) || I <- lists:seq(1, 100)],
    put(test_r, [ets:insert(test_r, #rank_rc{rid = I, idx = I}) || I <- lists:seq(1, 100)]),
    Fun1 = fun(_) ->
                   L = ets:tab2list(test_r),
                   get_rank(L)
           end,
    Fun2 = fun(_)->
                   Ms = [{#rank_rc{idx = '$1', _ = '_'}, [{'andalso', {'>=','$1', 1}, {'=<', '$1', 100}}], ['$_']}],
                   {L, _} = ets:select(test_r, Ms, 100)
           end,
    Fun3 = fun(_) ->
                   get(test_r)
           end,
    ptester:run(N,
                [
                 {"ets:tab2list", Fun1}
                 ,{"ets:select", Fun2}
                 ,{"erlang:get", Fun3}
                ]).

get_rank(List) ->
    get_rank(1, 101, List, []).
get_rank(Satrt, Satrt, _List, L) ->
    L;
get_rank(Satrt, End, List, L) ->
    case lists:keyfind(Satrt, #rank_rc.idx, List) of
        false ->
            %% 排行榜未满
            L;
        Rf ->
            get_rank(Satrt+1, End, List, [Rf|L])
    end.

tuple(N) ->
    R = #role{},
    Data = {[{skill_play,9,2,501436,0,<<>>,
        [{effect_play,58,9,2,5014305,1,1,-61948,0,[],[],-1,1,[],0,501436,0,0,
             0,0,[]},
         {effect_play,59,9,9,8351402,1,0,0,204930,[],[],-1,0,[],0,835142,0,0,
             0,0,[]},
         {effect_play,60,9,2,5014315,1,1,-61948,0,[],[],-1,1,[],0,501436,0,0,
             0,0,[]},
         {effect_play,61,9,9,8351402,1,0,0,204930,[],[],-1,0,[],0,835142,0,0,
             0,0,[]},
         {effect_play,62,9,2,5014325,1,1,-61948,0,[],[],-1,1,[],0,501436,0,0,
             0,0,[]},
         {effect_play,63,9,9,8351402,1,0,0,204930,[],[],-1,0,[],0,835142,0,0,
             0,0,[]},
         {effect_play,64,9,9,5014331,1,0,0,204930,[],[],-1,0,[],0,501436,0,0,
             0,0,[]},
         {effect_play,65,2,2,5012401,1,0,379,379,[],[],-1,0,[],0,501241,0,0,
             0,0,[]}]}],
   [{buff_play,9,31010,2,0,2,0,0,0,25},
    {buff_play,9,31020,2,0,2,0,0,0,26},
    {buff_play,9,31170,999,997,3,0,0,0,8}],
   0,[]},
    Fun1 = fun(I) ->
        element(I rem 100 + 1, R)
    end,
    Fun2 = fun(I) ->
        tuple_size(R) > I rem 100
    end,
    Fun3 = fun(I) ->
        erlang:append_element(R, I rem 100)
    end,
    Fun4 = fun(_I) ->
        proto_200:convert_data(20004, Data)
    end,
    ptester:run(N,
                [
                 {"element", Fun1}
                 ,{"get_size", Fun2}
                 ,{"appand", Fun3}
                 ,{"convert", Fun4}
                ]).

test_file(N) ->
    Fun1 = fun(I) ->
        replay_hall_file:replay_info_path(I, true)
    end,
    Fun2 = fun(I) ->
        replay_hall_file:replay_info_path(I, false)
    end,
    Fun3 = fun(I) ->
        Path = replay_hall_file:replay_info_path(I, false),
        filelib:is_file(Path)
    end,
    Fun4 = fun(I) ->
        replay_hall_file:load_replay_info(I)
    end,
    ptester:run(N, [
            {"file1", Fun1}
            ,{"file2", Fun2}
            ,{"file3", Fun3}
            ,{"file4", Fun4}
    ]).

test_date(N) ->
    Fun1 = fun(I) ->
        date:next_time_correction(I)
    end,
    ptester:run(N, [
            {"next_time_correction", Fun1}
    ]).

%% @doc 写日志文件性能测试 log_proc模块
write_file_log(N) ->
    {ok, F1} = file:open("file_1.log", [append, raw, {delayed_write, 16 * 1024, 2}]),
    {ok, F2} = file:open("file_2.log", [append, raw, {delayed_write, 16 * 1024, 2}]),
    Sample =
        #{"account_id" => <<"abp1">>,
          "account_name" => <<"abp1">>,
          "career" => <<229,143,172,229,148,164,229,184,136>>,
          "carrier" => <<>>,
          "channel_name" => <<"demo">>,
          "chr_id" => <<"1_gylocal_1">>,
          "chr_level" => 43,
          "chr_level_vip" => 0,
          "chr_name" => <<230,154,151,228,185,139,229,135,175,228,188,138>>,
          "date_time" => <<"2018-07-20 14:58:22">>,
          "device_id" => <<"mac">>,
          "device_key" => <<>>,
          "device_type" => <<"mac">>,
          "gameserver_no" => 1,
          "gender" => <<230,151,160>>,
          "header_type" => <<"virtual-items">>,
          "info" => <<229,137,175,230,156,172,233,162,157,229,164,150,229,165,150,229,138,177,105,100,58,50,50>>,
          "ip" => <<"192.168.2.113">>,
          "item_id" => 10102,
          "item_name" => <<231,178,190,231,130,188,231,159,179>>,
          "log_id" => 314,
          "net_type" => <<230,149,176,230,141,174>>,
          "op_count" => 115,
          "os" => <<>>,
          "platform_name" => <<"gylocal">>,
          "product_name" => <<"sszg">>,
          "resolution" => <<>>,
          "session_id" => <<"1_gylocal_1_1532066219_1">>,
          "type_name" => <<229,137,175,230,156,172>>,
          "version" => <<"v1">>,
          "info_1" => <<229,137,175,230,156,172,233,162,157,229,164,150,229,165,150,229,138,177,105,100,58,50,50>>,
          "info_2" => <<229,137,175,230,156,172,233,162,157,229,164,150,229,165,150,229,138,177,105,100,58,50,50>>,
          "info_3" => <<229,137,175,230,156,172,233,162,157,229,164,150,229,165,150,229,138,177,105,100,58,50,50>>,
          "info_4" => <<229,137,175,230,156,172,233,162,157,229,164,150,229,165,150,229,138,177,105,100,58,50,50>>,
          "info_5" => <<229,137,175,230,156,172,233,162,157,229,164,150,229,165,150,229,138,177,105,100,58,50,50>>,
          "info_6" => <<229,137,175,230,156,172,233,162,157,229,164,150,229,165,150,229,138,177,105,100,58,50,50>>,
          "info_7" => <<229,137,175,230,156,172,233,162,157,229,164,150,229,165,150,229,138,177,105,100,58,50,50>>,
          "info_8" => <<229,137,175,230,156,172,233,162,157,229,164,150,229,165,150,229,138,177,105,100,58,50,50>>
         },
    EncodeFun = json:encoder([{utf8, true}]),
    Fun1 = fun(_Inc) -> write_file_log_1(F1, EncodeFun, Sample) end,
    Fun2 = fun(_Inc) -> write_file_log_2(F2, Sample) end,
    FunL = [{"write_1", Fun1}, {"write_2", Fun2}],
    ptester:run(N, FunL),
    file:close(F1),
    file:close(F2),
    ok.

write_file_log_1(_F, _EncodeFun, #{"header_type" := <<"chat">>}) ->
    put(chat, true),
    true;
write_file_log_1(F, EncodeFun, Log) ->
    try
        Bin = util:fbin("~ts~n", [list_to_binary(EncodeFun({struct, maps:to_list(Log)}))]),
        ok = file:write(F, Bin),
        true
    catch
        Type:Reason ->
            ?ERR("ERR===>Type:~w,Reason:~w", [Type, Reason]),
            false
    end.

write_file_log_2(_F, #{"header_type" := <<"chat">>}) ->
    put(chat, true),
    true;
write_file_log_2(F, Log) ->
    case catch util:fbin("~ts~n", [json:encode({struct, maps:to_list(Log)})]) of
        Bin when is_binary(Bin) ->
            case catch file:write(F, Bin) of
                ok -> ok;
                Err ->
                    ?ERR("写日志操作失败: ~w", [Err])
            end,
            true;
        _Err ->
            ?ERR("err===>~w", [_Err]),
            false
    end.

test_2(_, _, N) ->
    ets:insert(arena_champion_ext, {test, []}),
    Fun = fun({K,V}) ->
        L = arena_champion_lib:get_ext(test, []),
        ets:insert(arena_champion_ext, {test, [{K,V} | L]})
    end,
    [Fun({I,I * N}) || I <- lists:seq(1, 10)],
    ?INFO("====~w", [arena_champion_lib:get_ext(test, [])]).
    

check_data() ->
    put(check_info, #{}),
    ?P("============check_skill_data_start~n"),
    skill_data:check_skill_data(),
    ?P("============check_skill_data_end~n"),
    ?P("============check_unit_data_start~n"),
    unit_data:check_unit_data(),
    ?P("============check_unit_data_end~n"),
    ?P("============check_dungeon_data_start~n"),
    check_dungeon_data(),
    ?P("============check_dungeon_data_end~n"),
    ?P("============check_partner_data_start~n"),
    check_partner_data(),
    ?P("============check_partner_data_end~n"),
    ?P("============check_guild_dun_data_start~n"),
    check_guild_dun_data(),
    ?P("============check_guild_dun_data_end~n"),
    ?P("============check_holy_eqm_data_start~n"),
    check_holy_eqm_data(),
    ?P("============check_holy_eqm_data_end~n"),
    ?P("============check_robot_data_start~n"),
    check_robot_data(),
    ?P("============check_robot_data_end~n"),
    ?P("============check_holiday_data_start~n"),
%%    check_holiday_data(),
    ?P("============check_holiday_data_end~n"),
    %% check_adventure_data(),
    erase(check_info),
    ok.

is_check_data(Key) ->
    Map = get(check_info),
    put(check_info, maps:put(Key, 1, Map)),
    maps:get(Key, Map, 0) =:= 0.

check_dungeon_data() ->
    [check_dungeon_data_chapter(I) || I <- dungeon_data:list_chapter(1)].
check_dungeon_data_chapter(ChapterId) ->
    [check_dungeon_data_id(Id) || Id <- dungeon_data:list({1, ChapterId})].
check_dungeon_data_id(DunId) ->
    #dungeon_data{unit_id = UnitId, hook_unit_id = HookUnitId} = dungeon_data:get(DunId),
    unit_data:check_unit_data_id_scene(UnitId),
    unit_data:check_unit_data_id_scene(HookUnitId).

check_guild_dun_data() ->
    [check_guild_dun_data_f_id(I) || I <- guild_dun_data:get_all_fid()].
check_guild_dun_data_f_id(Fid) ->
    [check_guild_dun_data(Id) || {Id, _} <- guild_dun_data:get_boss_ids(Fid)].
check_guild_dun_data(BossId) ->
    UnitId = guild_dun_data:get_unit_id(BossId),
    unit_data:check_unit_data_id_scene(UnitId).

check_holiday_data() ->
    check_camp_id_repeat(holiday_role_data:all_son() ++ holiday_role_data:all_son2(), #{}),
    put(check_holiday_data, #{}),
    [check_holiday_data_id(Id) || Id <- holiday_role_data:all_son() ++ holiday_role_data:all_son2()].

check_camp_id_repeat([], IdMap) ->
    IdMap;
check_camp_id_repeat([Id | T], IdMap) ->
    case maps:get(Id, IdMap, 0) of
        0 -> check_camp_id_repeat(T, maps:put(Id, 1, IdMap));
        _ ->
            ?DATA_ERR("活动ID重复了:~w", [Id]),
            check_camp_id_repeat(T, IdMap)
    end.

check_holiday_data_id(Id) ->
    case is_check_data({holiday, Id}) of
        true ->
            case holiday_role_data:get_open(Id) of
                #holiday{bid = Bid, start_time = StartTime, end_time = EndTime} ->
                    check_holiday_bid_time(Bid, StartTime, EndTime);
                _ ->
                    case holiday_role_data:get(Id) of
                        #holiday{bid = Bid, start_time = StartTime, end_time = EndTime} ->
                            check_holiday_bid_time(Bid, StartTime, EndTime);
                        _ ->
                            pass
                    end
            end;
        _ ->
            pass
    end.

check_holiday_bid_time(Bid, StartTime, EndTime) ->
    Map = get(check_holiday_data),
    case maps:get(Bid, Map, []) of
        List = [_ | _] ->
            check_time(Bid, List, StartTime, EndTime);
        _ ->
            put(check_holiday_data, maps:put(Bid, [{StartTime, EndTime}], Map)),
            pass
    end.

check_time(_Bid, [], _StartTime, _EndTime) ->
    pass;
check_time(Bid, [{ST, ET} | T], StartTime, EndTime) ->
    Map = get(check_holiday_data),
    case (StartTime >= ST andalso StartTime =< ET) orelse (EndTime >= ST andalso EndTime =< ET) of
        true ->
%%            ?DATA_ERR("同一时间段内配置了多个相同Bid====~w", [{Bid, StartTime, EndTime, ST, ET}]);
            ok;
        _ ->
            put(check_holiday_data, maps:put(Bid, [{StartTime, EndTime}], Map)),
            check_time(Bid, T, StartTime, EndTime)
    end.

check_adventure_data() ->
    check_adventure_data(1).
check_adventure_data(N) ->
    case adventure_data:get_floor(N) of 
        D = #{init_evts := InitEvts, evt_list := EvtList} ->
            [check_adventure_data_evt(EvtId) || EvtId <- InitEvts],
            [check_adventure_data_evt(EvtId) || {EvtId, _} <- EvtList],
            [check_adventure_data_evt(EvtId) || {_, EvtId} <- maps:get(pos_evt_list, D, [])],
            check_adventure_data(N + 1);
        _ -> pass 
    end.
check_adventure_data_evt(EvtId) ->
    case adventure_data:get_evt(EvtId) of
        #{evt_type := EvtType} when EvtType =:= npc orelse EvtType =:= npc2 ->
            case adventure_data:list_npc_talk(EvtId) of 
                [_ | _] -> pass;
                _ -> ?DATA_ERR("err_evt_id_not_npc_talk==~w", [EvtId]) 
            end;
        _ -> pass 
    end.

%% 检查伙伴数据
check_partner_data() ->
    [check_partner_data_id(Id) || Id <- partner_data:list()].
check_partner_data_id(Id) ->
    #partner_base_data{other_skills = SkillIds, init_star = InitStar} = partner_data:get_base(Id),
    [skill_data:check_skill_data_id(SId) || SId <- SkillIds],
    Stars = partner_data:get_stars_by_bid(Id),
    Skills = partner_data:get_skills({Id, lists:max(Stars)}),
    SkillIds1 = [begin skill_data:check_skill_data_id(element(2, I)), element(2, I) end || I <- Skills] ++ SkillIds,
    OrderSkillIds = partner_data:get_skill_order({Id, lists:max(Stars)}),
    case OrderSkillIds of 
        [] -> ?DATA_ERR("伙伴[~w]没有配置出招技能", [Id]);
        _ -> skip 
    end,
    [catch check_skill_data_group(Group, SkillIds1, {partner_data_skill_order, Id}) || Group <- OrderSkillIds],
    case lists:member(InitStar, Stars) of 
        true ->
            pass;
        _ ->
            ?DATA_ERR("伙伴[~w]初始星级[~w]存在问题:~w", [Id, InitStar, Stars]) 
    end.

check_skill_data_group(Group, SkillIds, From) ->
    case [SkillId || SkillId <- SkillIds, (skill_data:get_skill(SkillId))#skill_data.group == Group] of 
        [SkillId | _] -> 
            skill_data:check_skill_data_active(SkillId, From);
        _ ->
            ?DATA_ERR("技能组[~w]不在所有技能~w中存在:~w", [Group, SkillIds, From])
    end.

%% 检查神装状态
check_holy_eqm_data() ->
    [check_holy_eqm_data(GroupId) || GroupId <- partner_holy_eqm_data:group_list()].
check_holy_eqm_data(GroupId) ->
    List = partner_holy_eqm_data:attr_rand_list(GroupId),
    AttrMaxL = partner_holy_eqm_data:get_group_max(GroupId),
    [check_holy_eqm_max_data(GroupId, D) || D <- AttrMaxL],
    [check_holy_eqm_rand_data(D, GroupId, AttrMaxL) || D <- List],
    ok.

check_holy_eqm_rand_data(#holy_eqm_attr_data{attr = AttrId, val_range = {MinVal, MaxVal}}, GroupId, AttrMaxL) ->
    case lists:keyfind(AttrId, 1, AttrMaxL) of
        _ when AttrId =:= undefined ->
            ?DATA_ERR("神装的~w随机库有不存在的技能", [GroupId]);
        {_, MaxLimit, _} ->
            case MaxLimit >= MinVal andalso MaxLimit >= MaxVal of
                true -> pass;
                _ ->
                    ?DATA_ERR("神装的~w随机库~w属性有超出最大范围", [GroupId, AttrId])
            end;
        _ ->
            ?DATA_ERR("神装的~w随机库~w属性没有配最大属性", [GroupId, AttrId])
    end;
check_holy_eqm_rand_data(_, GroupId, _) ->
    ?DATA_ERR("神装的~w随机库中存在异常配置", [GroupId]).

check_holy_eqm_max_data(_, {_, _, 0}) -> pass;
check_holy_eqm_max_data(GroupId, {AttrId, _, 1}) ->
    ?DATA_ERR("神装的~w随机库~w的属性允许可重复", [GroupId, AttrId]);
check_holy_eqm_max_data(GroupId, _) ->
    ?DATA_ERR("神装的~w随机库最大值里有错误配置", [GroupId]).

check_robot_data() ->
    [check_robot_data(Id) || Id <- robot_data:list()].
check_robot_data(Id) ->
    case robot_data:get(Id) of 
        #{partners := Partners, formation := Formation, lev := Lev, face := Face} ->
            Fun = fun(Info) ->
                case Info of
                    {PId, _, Star, _} ->
                        partner_data:get_skills({PId, Star}),
                        check_partner_data_id(PId);
                    {PId, _, Star, _, _} ->
                        partner_data:get_skills({PId, Star}),
                        check_partner_data_id(PId);
                    _Err ->
                        ?DATA_ERR("err robot_id=~w err=~w", [Id, _Err])
                end
            end,
            [Fun(Data) || Data <- Partners];
        _ -> 
            ?DATA_ERR("机器人配置数据存在异常:~w", [Id]),
            skip 
    end.

resave_role(N) ->
    SrvId = <<"sygame_1">>,
    {ok, Min} = db:get_one("select min(rid) from role where srv_id = ?", [SrvId]),
    [spawn(fun() -> do_resave_role(I,N, max(0,Min-1) + I, SrvId) end) || I <- lists:seq(1, N)].
do_resave_role(Idx, Max, Id, SrvId) ->
    put('@timer_idx', 1),
    put('@conn_pid', self()),
    case catch role_data:local_fetch(by_id, {Id, SrvId}) of
        {ok, normal, Role = #role{}} ->
            {ok, NRole} = role_login:do(Role#role{link = #link{conn_pid = self()}}),
            role_data:save_base(NRole),
            case Id rem 100 of 
                Idx -> io:format("doing,idx=~w, max=~w, id=~w~n", [Idx, Max, Id]);
                _ -> pass 
            end,
            do_resave_role(Idx, Max, Id + Max, SrvId);
        _ ->
            io:format("finish_num,idx=~w, max=~w, id=~w~n", [Idx, Max, Id])
    end.

calc_partner() ->
    L = [
        {948, <<"symlf_152">>}
        ,{625, <<"symlf_214">>}
        ,{3157, <<"symlf_245">>}
        ,{2291, <<"symlf_229">>}
        ,{3698, <<"symlf_280">>}
        ,{3052, <<"symlf_265">>}
        ,{1275, <<"symlf_302">>}
        ,{3428, <<"symlf_197">>}
        ,{3170, <<"symlf_266">>}
        ,{1302, <<"symlf_117">>}
        ,{324, <<"symlf_51">>}
        ,{1875, <<"symlf_302">>}
    ],
    [calc_partner(I) || I <- L].
calc_partner({Rid, SrvId}) ->
    Ret = cluster_lib:call(SrvId, gm_tools, info, [{Rid, SrvId}, func, {partner_lib, gm_partner_num, [role]}]),
    ?P("~w:~s ret=> ~p~n", [Rid, SrvId, Ret]),
    {{Rid, SrvId}, Ret}.

str_match(S) ->
    re:run(S, "(\\w+)=([^\\s>]+)", [unicode, {capture, [1,2], list}, global]).

test_log() ->
    ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("测试"), ?LS("测试内容")).

kill_egd() ->
    ?P("======~w~n", [length(erlang:processes())]),
    [kill_egd(Pid) || Pid <- erlang:processes()],
    ?P("======~w~n", [length(erlang:processes())]),
    ok.
kill_egd(Pid) ->
    case erlang:process_info(Pid,current_function) of 
       {current_function,{egd,loop,1}} -> 
            ?P("关掉验证码进程:~w~n", [Pid]),
            erlang:unlink(Pid),
            egd:destroy(Pid),
            ok;
        _ -> skip 
    end.

gm_mail() ->
    case sys_env:get(gm_mail) of 
        undefined ->
            L = gm_mail_roles(),
            [gm_mail(I) || I <- L],
            sys_env:set(gm_mail, true);
        _ -> skip 
    end.
gm_mail({Rid, SrvId, Items}) ->
    case sys_lib:is_local(SrvId) of 
        true ->
            mail:local_send({Rid, SrvId}, {?T("每日礼包调整补偿公告"),?T("亲爱的冒险者大人：
    因收到大量玩家反馈，希望将【每日礼包】调整回原有形式，我们于2020年2月8日 17：15 对【每日礼包】活动及【英魂商店】活动进行了不停服调整更新。
    现将对<div fontcolor=#8b0715>在更新之前获取了【英魂之心】</div>的用户进行活动奖励调整补偿，补偿规则如下：
    <div fontcolor=#8b0715>2020年2月8日 17：15之前</div>获取到【英魂之心】的用户，将会根据<div fontcolor=#8b0715>更新时背包内所拥有的【英魂之心】数量</div>按照<div fontcolor=#8b0715>1：100的比例</div>，获得对应的钻石补偿
    （例：小助手在更新时拥有8个【英魂之心】，那么就会获取到 8*100 = 800钻石 的额外补偿，<div fontcolor=#8b0715>【英魂之心】也不会被收回</div>）
    附件是您所获得的补偿，请查收确认。
    
    *<div fontcolor=#8b0715>注：由于数据量较大，部分玩家可能存在发放延迟的情况，造成不便，还请谅解。</div>"), [], Items, ?T("每日礼包调整补偿公告")}),
            ?INFO("gm_mail====~w,~s: ~w", [Rid, SrvId, Items]);
        _ -> 
            skip 
    end.

gm_mail_roles() ->
    [
    ].
