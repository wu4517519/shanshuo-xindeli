%%----------------------------------------------------
%% 测试器AI处理
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(tester_ai_base).
-compile(export_all).
-include("common.hrl").
-include("tester.hrl").
-include("item.hrl").
-include("role.hrl").
-include("guild.hrl").
-include("assets.hrl").
-include("pos.hrl").
-include("attr.hrl").
-include("say.hrl").
-include("formation.hrl").
-include("map.hrl").
-include("dungeon.hrl").

-define(loop_flag, true).
-define(maps, map_data:ids(start)).

%% AI模块需实现方法
-callback init(Tester::#tester{}) -> NewTester :: #tester{}.
-callback act_list(Mod::atom()) -> [Act :: atom()].
-callback handle(Mod::atom(), #tester{}) -> {ok, #tester{}} | {break, #tester{}} | {stop, #tester{}} | {restart, #tester{}}.

%% 初始化
init(Tester = #tester{mod = Mod}) ->
    case set_ai_mod(Mod) of
        ?MODULE -> do_init(Tester#tester{ai_mod = ?MODULE});
        AiMod -> AiMod:init(Tester#tester{ai_mod = AiMod})
    end.
do_init(Tester = #tester{mod = robot}) -> Tester;
do_init(Tester = #tester{mod = demo}) -> Tester#tester{next_add = 6000};
do_init(Tester) -> Tester.

%% @设置AI模块
set_ai_mod(questgm) -> tester_ai_quest;
set_ai_mod(_Mod) -> ?MODULE.

%% 更新AI模式
update_ai_mod(#tester{mod = all}, _Mod, _Event) -> util:rand_list(mod()); %% 所有模式随机切换
update_ai_mod(_Tester, Mod, _Event) -> Mod.

%% 所有模式
mod() ->
    [
        robot
        ,demo
    ].

act_list(robot) -> [init, rand_restart, rand_lev, rand_proto, guild, vip, dun, arena, partner, star_tower, endless_expedition, primus];
act_list(demo) -> [rand_restart, rand_proto, rand_lev, guild, vip, dun, arena, partner, escort];
act_list(arena) -> [gm1, rand_restart, rand_proto, rand_lev, arena, partner];
act_list(boss) -> [gm1, rand_restart, rand_proto, rand_lev, boss];
act_list(escort) -> [gm1, init, rand_restart, escort];
act_list(zswar) -> [gm1, rand_restart, rand_proto, zswar];
act_list(sky) -> [gm1, rand_restart, rand_proto, sky];
act_list(arena_elite) -> [gm1, rand_restart, rand_proto, arena_elite];
act_list(_Mod) -> [gm].

%% 执行AI
do(Tester = #tester{mod = Mod, ai_mod = AiMod}) ->
    reaction_time(Mod),
    handle(AiMod:act_list(Mod), Tester).

%%------------------------------
%% 内部方法
%%------------------------------
%%
%% reaction_time(robot) ->
%%     put(reaction_time, util:rand(500, 2500)); %% 反应速度
reaction_time(_) -> ok.

%% AI动作
handle([I | T], Tester = #tester{ai_mod = AiMod}) ->
    put(ai_act, I),
    %% ?INFO("==================== ~w", [I]),
    case AiMod:handle(I, Tester) of
        {ok, NewTester} -> handle(T, NewTester);
        {break, NewTester} -> NewTester;
        {stop, NewTester} -> do_ai({stop}, NewTester);
        {restart, NewTester} ->  do_ai({restart}, NewTester);
        NewTester -> NewTester
    end;
handle(init, Tester = #tester{}) ->
    case put(ai_init, true) of
        undefined ->
            tester:pack_send(20060, {3}),
            tester:pack_send(10343, {util:fbin("~wro~w", [util:rand(1,5000), util:rand(1, 5000)]), util:rand(0,1)});
        _ -> pass 
    end,
    {ok, Tester};
handle(gm, Tester = #tester{}) ->
    case put(ai_gm, true) of
        undefined ->
            tester:pack_send(10399, {util:rand_list([<<"设等级 30"/utf8>>, <<"设等级 40"/utf8>>])}),
            ok;
        _ ->
            skip
    end,
    {ok, Tester};
handle(gm1, Tester = #tester{}) ->
    case put(ai_gm, true) of
        undefined ->
            tester:pack_send(10399, {util:rand_list([<<"设等级 50"/utf8>>])});
        _ -> skip
    end,
    {ok, Tester};
handle(break, Tester) ->
    {break, Tester};
handle(in_combat, Tester) ->
    case get(in_combat) of
        ?true -> {break, Tester};
        _ -> {ok, Tester}
    end;
handle(rand_combat, Tester) ->
    case util:rand(1, 50) of
        _ -> skip
    end,
    {ok, Tester};
handle(rand_restart, Tester) -> %% 随机重新登录
    case util:rand(1, max(1, 2000 - get(acc_time) div 10)) of
        1 -> do_ai({restart}, Tester);
        _ -> {ok, Tester}
    end;
handle(rand_lev, Tester = #tester{lev = Lev}) ->
    case util:rand(1, 100) of
        1 -> tester:pack_send(10399, {util:fbin("加经验 ~w", [util:rand(100, 500)])});
        2 ->
            Max = 100,
            case Lev >= Max of
                true -> Max;
                false ->
                    tester:pack_send(10399, {util:fbin("设等级 ~w", [util:rand(Lev, Max)])})
            end;
        _ -> skip
    end,
    {ok, Tester};
handle(rand_proto, Tester = #tester{lev = Lev, name = _Name}) -> %% 发随机协议号
    case util:rand(1, 500) of
        1 -> tester:pack_send(10800, {});
        2 -> tester:pack_send(10802, {});
        3 -> tester:pack_send(10399, {util:fbin("邮件测试 [{1,~w}]", [util:rand(2, 20)])});
        4 -> tester:pack_send(13320, {});
        5 -> tester:pack_send(10399, {?T("加属性")});
        _ -> skip
    end,
    case util:rand(1, 200) of
        1 -> tester:pack_send(12762, {util:rand_list([?say_channel_world, ?say_channel_map]), 0, util:rand_list([<<"压力测试中......这是一句很长很长的话????"/utf8>>, <<"标点符号集合:?}[\"@#$%^^&(*&_+!~,.'/]:|"/utf8>>])});
        2 -> tester:pack_send(10399, {util:fbin("加经验 ~w", [util:rand(1, 1000)])});
        6 -> tester:pack_send(10399, {util:fbin("加伙伴 ~w", [util:rand_list(partner_data:list())])});
        7 -> tester:pack_send(10399, {util:fbin("伙伴等级 ~w", [Lev])});
        _ -> skip
    end,
    case util:rand(1, 300) of
        1 -> tester:pack_send(11000, {});
        2 -> tester:pack_send(20060, {util:rand(0, 10)});
        3 -> tester:pack_send(10399, {util:fbin("充值 100 ~w", [util:rand_list(charge_data:list())])});
        4 -> tester:pack_send(23200, {});
        5 -> tester:pack_send(23201, {util:rand_list([100,200,300,400, 1]), util:rand_list([1,2,10]), util:rand_list([1,3,4])});
        6 -> tester:pack_send(23203, {});
        7 -> tester:pack_send(23210, {});
        8 -> tester:pack_send(23214, {});
        9 -> tester:pack_send(23213, {util:rand_list([1000, 2000, 3000, 4000, 1])});
        10 -> tester:pack_send(23214, {});
        11 -> tester:pack_send(23215, {util:rand(1,100), util:rand(0,2)});
        _ -> skip
    end,
    {ok, Tester};
handle(guild, Tester = #tester{name = _Name, mod = _Mod, n = N}) ->
    case util:rand(1,50) of
        6 -> tester:pack_send(13501, {1,util:rand(0,1),util:rand(0,1000), <<>>});
        7 -> tester:pack_send(13507, {1,util:rand(0,1000)});
        10 -> tester:pack_send(13518, {});
        11 -> tester:pack_send(13519, {});
        12 -> tester:pack_send(13521, {util:fbin("~ts~ts~ts公告更新", [util:rand_list(random_name_data:arena_list(1)),util:rand_list(random_name_data:arena_list(2)),util:rand_list(random_name_data:arena_list(3))])});
        13 -> tester:pack_send(13522, {1, 20});
        14 -> tester:pack_send(13541, {});
        15 -> tester:pack_send(10399, {util:fbin("加联盟经验 ~w", [util:rand(1, 1000)])});
        16 -> tester:pack_send(10399, {util:fbin("清退联盟时间", [])});
        _ -> skip
    end,
    case util:rand(1, 1000 + N) of
        %% 1 -> tester:pack_send(13516, {});
        %% 2 -> tester:pack_send(13500, {0, util:fbin("盟~w~w", [Mod,N])});
        %% 8 -> tester:pack_send(13514, {});
        _ -> skip
    end,
    {ok, Tester};
handle(dun, Tester) ->
    case util:rand(1, 10) of 
        1 ->tester:pack_send(13003, {0});
        _ -> skip 
    end,
    case util:rand(1, 100) of
        1 -> tester:pack_send(13000, {});
        2 -> tester:pack_send(13002, {});
        4 -> tester:pack_send(13004, {});
        5 -> tester:pack_send(13006, {});
        6 -> tester:pack_send(13008, {});
        7 -> tester:pack_send(13009, {util:rand(1, 20)});
        8 -> tester:pack_send(10399, {?T("win")});
        9 -> tester:pack_send(13015, {10010});
        10 -> tester:pack_send(13017, {});
        11 -> tester:pack_send(13018, {});
        12 -> tester:pack_send(13020, {});
        13 -> tester:pack_send(13031, {util:rand(1, 4) * 100 + util:rand(1, 9)});
        14 -> tester:pack_send(13032, {util:rand(1, 4) * 100 + util:rand(1, 9)});
        _ -> skip 
    end,
    {ok, Tester};
handle(vip, Tester) ->
    case util:rand(1, 1000) of
        1 -> tester:pack_send(16700, {});
        2 -> tester:pack_send(16710, {});
        3 -> tester:pack_send(16711, {util:rand(0,15)});
        4 -> tester:pack_send(10399, {util:fbin("充值 100 ~w", [util:rand_list(charge_data:list())])});
        5 -> tester:pack_send(16705, {});
        6 -> tester:pack_send(16706, {util:rand(1,2)});
        _ -> skip
    end,
    {ok, Tester};
handle(arena, Tester) ->
    Rand = util:rand(1, 200),
    case Rand of
        1 -> tester:pack_send(20200, {});   
        2 -> tester:pack_send(20201, {});       
        3 -> 
            tester:pack_send(20060, {3}),
            tester:pack_send(10399, {?T("剧情章节通关")});
        4 -> tester:pack_send(20206, {});       
        5 -> tester:pack_send(20207, {util:rand(1, 10)});
        6 -> tester:pack_send(10399, {?T("5点更新")});
        7 -> tester:pack_send(10399, {?T("win")});
        9 -> tester:pack_send(20208, {});          
        10 -> tester:pack_send(20209, {util:rand(1, 10)});          
        11 -> tester:pack_send(20220, {});          
        12 -> tester:pack_send(20221, {});          
        13 -> tester:pack_send(20222, {});          
        _ -> skip
    end,
    {ok, Tester};
handle(boss, Tester) ->
    Rand = util:rand(1, 12),
    case Rand of
        1 -> tester:pack_send(20500, {});   
        2 -> tester:pack_send(20501, {util:rand_list(boss_data:list_boss())});       
        3 -> tester:pack_send(20502, {util:rand_list(boss_data:list_boss())});       
        5 -> tester:pack_send(20530, {});
        6 -> tester:pack_send(20531, {});
        7 -> tester:pack_send(20532, {util:rand_list(boss_data:list_world_boss())});       
        8 -> tester:pack_send(20533, {util:rand_list(boss_data:list_world_boss())});       
        9 -> tester:pack_send(20535, {});
        10 -> tester:pack_send(20537, {util:rand_list(boss_data:list_world_boss())});       
        _ -> skip
    end,
    {ok, Tester};
handle(star_tower, Tester) ->
    Rand = util:rand(1, 100),
    case Rand of
        1 -> tester:pack_send(11320, {});
        2 -> tester:pack_send(11321, {});
        5 -> tester:pack_send(11324, {util:rand(1,200)});
        6 -> tester:pack_send(11325, {util:rand(1,200)});
        7 -> tester:pack_send(11327, {});
        8 -> tester:pack_send(11328, {util:rand(1,50)});
        _ -> tester:pack_send(11322, {util:rand(1,200)})
    end,
    {ok, Tester};
handle(endless_expedition, Tester) ->
    Rand = util:rand(1, 100),
    case Rand of
        1 -> tester:pack_send(24400, {});
        2 -> tester:pack_send(24401, {util:rand(1,20)});
        3 -> tester:pack_send(24402, {util:rand(1,20)});
        4 -> tester:pack_send(24409, {});
        5 -> tester:pack_send(24404, {});
        6 -> tester:pack_send(24405, {});
        7 -> tester:pack_send(24406, {});
        8 -> tester:pack_send(24407, {util:rand(1,100)});
        9 -> tester:pack_send(23900, {});
        10 -> tester:pack_send(23902, {});
        11 -> tester:pack_send(23904, {util:rand(1,40)});
        12 -> tester:pack_send(23905, {});
        13 -> tester:pack_send(23906, {});
        14 -> tester:pack_send(23907, {});
        15 -> tester:pack_send(23908, {util:rand(1,40)});
        16 -> tester:pack_send(23910, {});
        17 -> tester:pack_send(23911, {util:rand(1,3) * 100 + util:rand(1,4)});
        _ -> skip
    end,
    {ok, Tester};
handle(primus, Tester) ->
    Rand = util:rand(1, 200),
    case Rand of
        1 -> tester:pack_send(20700, {});
        2 -> tester:pack_send(20701, {});
        3 -> tester:pack_send(20702, {util:rand(1,6), util:rand(1,10)});
        4 -> tester:pack_send(20703, {util:rand(1,6)});
        _ -> skip
    end,
    {ok, Tester};
handle(pause, Tester) ->
    case util:rand(1, 5) of
        1 -> put(ai_next_time, util:rand(1000, 5000)), Tester;
        _ -> {ok, Tester}
    end;
handle(ai, Tester = #tester{ai_mod = AiMod}) ->
    case get(ai) of
        [I | T1] ->
            put(ai, T1),
            AiMod:do_ai(I, Tester);
        _ ->
            {ok, Tester}
    end;
handle(not_save_gm, Tester) ->
    case put(not_sav_gm, true) of
        undefined ->
            tester:cmd(test_misc_rpc, gm_cmd, {"不存档"});
        _ ->
            skip
    end,
    {ok, Tester};
handle(partner, Tester) ->
    case util:rand(1, 100) of
        1 -> tester:pack_send(11000, {});
        2 -> tester:pack_send(11003, {util:rand(1, 100)});
        3 -> tester:pack_send(11004, {util:rand(1, 100)});
        4 -> tester:pack_send(11010, {util:rand(1, 100), 0});
        5 -> tester:pack_send(11011, {util:rand(1, 100), 0});
        7 -> tester:pack_send(11009, {});
        8 -> tester:pack_send(11010, {util:rand(1, 100), util:rand(1, 1000)});
        9 -> tester:pack_send(11011, {util:rand(1, 1000), util:rand(1, 1000)});
        10 -> tester:pack_send(11015, {util:rand(1, 100), util:rand(0, 1)});
        11 -> tester:pack_send(11016, {util:rand(1, 100)});
        12 -> tester:pack_send(11040, {});
        _ -> skip
    end,
    {ok, Tester};
handle(escort, Tester = #tester{id = {_, Sid}}) ->
    tester:pack_send(11200, {}),
    case util:rand(1, 20) of
        1 -> tester:pack_send(24000, {util:rand(1, 200), Sid});
        2 -> tester:pack_send(24001, {util:rand(1, 200)});
        3 -> tester:pack_send(24002, {});
        4 -> tester:pack_send(24003, {});
        5 -> tester:pack_send(24004, {});
        6 -> tester:pack_send(24006, {});
        7 -> tester:pack_send(24010, {util:rand(1, 200), Sid});
        8 -> tester:pack_send(24011, {util:rand(1, 200), Sid});
        9 -> tester:pack_send(24013, {util:rand(1, 100)});
        10 -> tester:pack_send(24014, {util:rand(1, 200), Sid, util:rand(1, 100), util:rand(1, 100)});
        11 -> tester:pack_send(24015, {util:rand(1, 200), Sid, util:rand(1, 100)});
        12 -> tester:pack_send(24017, {util:rand(1, 100)});
        13 -> tester:pack_send(24019, {});
        14 -> tester:pack_send(10399, {?T("5点更新")});
        15 -> tester:pack_send(10399, {?T("win")});
        16 -> tester:pack_send(10399, {?T("剧情副本全开")});
        17 -> tester:pack_send(10399, {util:rand_list([<<"设等级 50"/utf8>>])});
        _ -> skip
    end,
    {ok, Tester};
handle(arena_elite, Tester = #tester{id = {Id, Sid}}) ->
    tester:pack_send(10343, {util:fbin(?T("机器人~w"), [Id]), 0}),
    tester:pack_send(11211, {0}),
    tester:pack_send(24920, {2}),
    case util:rand(1, 15) of
        1 -> tester:pack_send(24900, {});
        2 -> tester:pack_send(24901, {});
        3 -> tester:pack_send(24902, {});
        4 -> tester:pack_send(24903, {});
        5 -> tester:pack_send(24904, {});
        6 -> tester:pack_send(24905, {});
        7 -> tester:pack_send(24910, {});
        8 -> tester:pack_send(24911, {util:rand(1, 200)});
        9 -> tester:pack_send(24915, {util:rand(1, 23)});
        10 -> tester:pack_send(24920, {util:rand(1, 2)});
        11 -> tester:pack_send(10399, {?T("0点更新")});
        12 -> tester:pack_send(10399, {?T("win")});
        13 -> tester:pack_send(10399, {?T("剧情副本全开")});
        14 -> tester:pack_send(10399, {util:rand_list([<<"设等级 50"/utf8>>])});
        _ -> skip
    end,
    {ok, Tester};
handle(zswar, Tester) ->
    case util:rand(1, 10) of
        1 -> tester:pack_send(21401, {});       % 报名
        2 -> tester:pack_send(21403, {});       % 报名
        3 -> tester:pack_send(21410, {});       % 报名
        4 -> tester:pack_send(21421, {util:rand(1,6)});       % 报名
        5 -> tester:pack_send(21425, {});       % 报名
        6 -> tester:pack_send(21427, {util:rand(1,2), util:rand(1, 10)});       % 报名
        _ -> skip
    end,
    {ok, Tester};
handle(sky, Tester) ->
    case util:rand(1, 13) of
        1 -> tester:pack_send(24300, {});
        2 -> tester:pack_send(24301, {});
        3 -> tester:pack_send(24302, {util:rand(800, 1000), <<"robot">>});
        4 -> tester:pack_send(24303, {util:rand(800, 1000), <<"robot">>});
        5 -> tester:pack_send(24304, {});
        6 -> tester:pack_send(24305, {});
        7 -> tester:pack_send(24306, {});
        9 -> tester:pack_send(24308, {});
        10 -> tester:pack_send(24309, {});
        11 -> tester:pack_send(24310, {});
        12 -> tester:pack_send(24311, {});
        13 -> tester:pack_send(24312, {});
        _ -> skip
    end,
    {ok, Tester};
handle([], Tester) -> %% 无事做
    {ok, Tester}.

%% 增加Ai
add_ai(L) when is_list(L) ->
    case get(ai) of
        L1 = [_ | _] -> put(ai, L1 ++ L);
        _ -> put(ai, L)
    end;
add_ai(Ai) ->
    add_ai([Ai]).

%% 执行Ai操作
do_ai({pack_send, Code, Data}, Tester) ->
    %% ?INFO("==============~w ~w", [Code, Data]),
    tester:pack_send(Code, Data),
    Tester;
do_ai({none}, Tester) ->
    Tester;
do_ai({logout}, Tester = #tester{quests = _QL, map_id = _MapId}) ->
    %% self() ! logout,
    self() ! {gestart},
    ?ERR("角色[~ts]自动跑失败，下线：map_id:~w quest:~w all_quests:~w plot_list: ~w", [get(name), _MapId, _QL, get(quests), get(plot_list)]),
    Tester;
do_ai({restart}, Tester) -> %% 重新登录自己
    erlang:send_after(1000, self(), {restart}),
    Tester;
do_ai({stop}, Tester) -> %% 退出自己
    erlang:send_after(1000, self(), stop),
    Tester;
do_ai(_Item, Tester) ->
    ?ERR("不存AI处理项：~w", [_Item]),
    Tester.

%% 获取字典
get_val(Key, DefVal) ->
    case get(Key) of
        undefined -> DefVal;
        Val -> Val
    end.

%% 判断指定操作次数
check_do_num(Key, Num) ->
    OldNum = get_val(Key, 0),
    case OldNum < Num of
        true ->
            put(Key, OldNum + 1),
            true;
        false -> false
    end.
