%%----------------------------------------------------
%% 公共定义文件
%% (不要随意在此添加新的定义)
%%
%% @author yeahoo2000@gmail.com
%%----------------------------------------------------
-ifndef(COMMON_H_H_).
-define(COMMON_H_H_, 1).

-define(DB, mysql_conn_pool).
-define(DB_ROLE, mysql_conn_pool_role).
-define(CLIENT_WEB, 1).
-define(CLIENT_IOS, 2).
-define(CLIENT_ANDROID, 3).

-define(GAME_NAME, <<"sszg">>).
-define(OSS_KEY, "cmRcnnv1ky43qwc2379m28VKpcjc58cycYb2myXz").
-define(OSS_CLI_KEY, "cmTc8^vv1k(,i2<}nc52-<#.lxz5>9m#2MMCYSD").

%% 数字型的bool值
-define(false, 0).
-define(true, 1).

%% 软引导类型
-define(push_recruit, 1).                       % 召唤软引导

%% 字体颜色类型
-define(color_white, 0).  %% 白色
-define(color_green, 1).  %% 绿色
-define(color_blue, 2).   %% 蓝色
-define(color_purple, 3). %% 紫色
-define(color_orange, 4). %% 橙色
-define(color_red, 5). %% 红色

%% 消息点击类型
-define(click_type_role, 3).            %% 角色
-define(click_type_partner, 4).         %% 伙伴
-define(click_type_combat_replay, 5).   %% 战斗录像
-define(click_type_guild_join, 6).      %% 申请入帮
-define(click_type_guild_mem_red_packet, 7). %% 联盟成员红包
-define(click_type_guild_show_red_packet, 8).%% 查看成员红包
-define(click_type_eqm, 10).%% 装备
-define(click_type_dial, 11).%% 转盘
-define(click_type_world_boss, 16).%% 世界BOSS

-define(click_type_role_click, 18).    %% 角色(可点击)
-define(click_type_hd_1013, 19).       %% 1013活动充值抽奖
-define(click_type_hd_5006, 20).       %% 5006活动砖石团购
-define(click_type_hd_1016, 21).       %% 1016充值转盘
-define(click_type_artiface, 22).      %% 神器分享
-define(click_type_halo, 23).          %% 光环分享
-define(click_type_artifact, 24).      %% 神器分享
-define(click_type_feat, 25).          %% 成就分享
-define(click_type_dungeon_team, 26).  %% 队伍分享
-define(click_type_answer, 27).        %% 答题求助
-define(click_type_guild_shipping_order, 28). %% 联盟远航求助
-define(click_type_share_partner, 29). %% 分享的英雄
-define(click_type_champion, 30).      %% 冠军赛
-define(click_type_holiday_boss, 31).  %% 活动BOSS
-define(click_type_guild_welcome, 32). %% 欢迎新人
-define(click_type_escort_help, 33).   %% 护送求助
-define(click_type_escort_quality, 34).%% 护送品质传闻
-define(click_type_holiday_buy, 35).   %% 活动购买跳转
-define(click_type_manth_card, 36).    %% 月卡购买跳转
-define(click_type_first_charge, 37).  %% 首充跳转
-define(click_type_recruit, 38).       %% 召唤跳转
-define(click_type_star_divination, 39). %% 观星跳转
-define(click_type_escort_double, 40). %% 护送双倍
-define(click_type_zs_war, 41).        %% 众神战
-define(click_type_arena, 42).         %% 竞技场
-define(click_type_adventure_plunder_help, 43).   %% 神界掠夺求助
-define(click_type_guild_dun_assemble, 44).  %% 联盟集结
-define(click_type_holiday_charge_back, 45).%% 充值返利
-define(click_type_hallows_step_up, 46). %% 圣器进阶
-define(click_type_holiday_fun_partner, 47).%% 神将热卖
-define(click_type_guild_war, 48).%% 联盟战
-define(click_type_share_item, 49).%% 物品分享
-define(click_type_primus, 50).   %% 神殿-最强仙尊
-define(click_type_combat_cluster_replay, 51).   %% 跨服战斗录像
-define(click_type_sky_ladder, 52).  %% 天梯跳转
-define(click_type_sky_ladder_hero_hall, 53).  %% 天梯英雄殿跳转
-define(click_type_recruit_holiday, 54).    %% 活动召唤
-define(click_type_arena_elite, 55).    %% 精英赛
-define(click_type_arena_elite_share, 56).    %% 精英赛分享记录
-define(click_type_combat_replay_hall, 57).   %% 跨服战斗录像
-define(click_type_arena_cluster, 58).  %% 跨服竞技场跳转
-define(click_type_arena_cluster_worship, 59).  %% 跨服竞技场膜拜跳转
-define(click_type_holiday_snatch, 60).       %% 勇者夺宝
-define(click_type_room_share_badges, 61).       %% 个人空间徽章分享
-define(click_type_room_share_feat, 62).         %% 个人空间成就分享
-define(click_type_room_share_honor, 63).        %% 个人空间荣誉分享
-define(click_type_room_share_grow, 64).         %% 个人空间成长之路分享
-define(click_type_cluster_champion, 65).      %% 周冠军赛
-define(click_type_recruit_holiday_elite, 66).      %% 精英召唤
-define(click_type_arena_team, 67).      %% 组队竞技场
-define(click_type_holiday_sprite_lottery, 68).    %% 精灵抽奖
-define(click_type_privilege_purple, 69).    %% 远航高级特权跳转
-define(click_type_privilege_orange, 70).    %% 远航豪华特权跳转
-define(click_type_recruit_holiday_lucky, 71).      %% 自选英雄召唤活动

%% 服务器运行中点错误及时上报类型定义
-define(error_create, 1).    %% 建号
-define(error_login, 2).     %% 登录
-define(error_ready, 3).     %% 准备
-define(error_pay, 4).       %% 充值相关
-define(error_sign, 5).      %% 登录验证
-define(error_zero_update, 6).      %% 0点更新
-define(error_uplev, 7).      %% 角色升级
-define(error_upviplev, 8).   %% 角色升级

-include("lib_log.hrl").

%% 语言翻译，返回给玩家的文本信息需要经过此宏的转换
-define(T(Text), lang:get(<<Text/utf8>>)).

%% 返回格式化二进制字符串
-define(BS(F, A), util:fbin(F, A)).
-define(S(F, A), io_lib:format(F, A)).

%% gen_server:call和gen_server:cast缩写
-define(lgs_call(Request), gen_server:call(?MODULE, Request)).
-define(lgs_cast(Request), gen_server:cast(?MODULE, Request)).
-define(lgs_send(Request), erlang:send(?MODULE, Request)).
-define(ggs_call(Request), gen_server:call({global, ?MODULE}, Request)).
-define(ggs_cast(Request), gen_server:cast({global, ?MODULE}, Request)).
-define(ggs_send(Request), global:send(?MODULE, Request)).
-define(gs_call(Dest, Request), gen_server:call(Dest, Request)).
-define(gs_cast(Dest, Request), gen_server:cast(Dest, Request)).

%% 自定义类型:平台标识
-type p() :: string().
%% 自定义类型:区号
-type z() :: non_neg_integer().
%% 自定义类型:服务器标识(实际上叫zone_id()更为合适，但为了兼容旧习惯，还是叫srv_id吧)
-type srv_id() :: bitstring().
%% 自定义类型:角色ID
-type role_id() :: {pos_integer(), srv_id()}.
-type guild_id() :: {pos_integer(), srv_id()}.
%% 自定义类型:单位ID
-type unit_id() :: {pos_integer(), pos_integer()}.
%% 自定义类型:位置
-type pos() :: {pos_integer(), non_neg_integer(), non_neg_integer()}.

-define(try_do_begin, try).
-define(try_do_end, catch _TryC:_TryE -> ?ERR("出错啦:~w : ~w error:~w", [_TryC, _TryE, erlang:get_stacktrace()]) end).
-define(try_do_end(ErrReturn), catch _TryC:_TryE -> ?ERR("出错啦:~w : ~w error:~w", [_TryC, _TryE, erlang:get_stacktrace()]), ErrReturn end).
-define(try_do_end(Err, ErrReturn), catch _TryC:_TryE -> ?ERR("出错啦:~w : ~w ErrInfo:~w error:~w", [_TryC, _TryE, ErrInfo, erlang:get_stacktrace()]), ErrReturn end).

%% 带catch的gen_server:call/2，返回{error, timeout} | {error, noproc} | {error, term()} | term() | {exit, normal}
%% 此宏只会返回简略信息，如果需要获得更详细的信息，请使用以下方式自行处理:
%% case catch gen_server:call(Pid, Request)
-define(CALL(_Call_Pid, _Call_Request, _Time_Out),
    case catch gen_server:call(_Call_Pid, _Call_Request, _Time_Out) of
        {'EXIT', _Call_Err} ->
            ?ERR("call_pid:~w req:~w timeout:~w get_stacktrace:~w", [_Call_Pid, _Call_Request, _Time_Out, erlang:get_stacktrace()]),
            case _Call_Err of
                {timeout, _} -> {error, timeout};
                {noproc, _} -> {error, noproc};
                {normal, _} -> {error, exit};
                _ -> {error, _Call_Err}
            end;
        _Call_Return -> _Call_Return
    end
).
-define(CALL(_Call_Pid, _Call_Request), ?CALL(_Call_Pid, _Call_Request, 10000)).
%% 带catch的gen_fsm:call/2，返回{error, timeout} | {error, noproc} | {error, term()} | term() | {exit, normal}
%% 此宏只会返回简略信息，如果需要获得更详细的信息，请使用以下方式自行处理:
%% case catch gen_server:sync_send_all_state_event(Pid, Request)
-define(GFCALL(_Call_Pid, _Call_Request, _Time_Out),
    case catch gen_fsm:sync_send_all_state_event(_Call_Pid, _Call_Request, _Time_Out) of
        {'EXIT', _Call_Err} ->
            ?ERR("call_pid:~w req:~w timeout:~w get_stacktrace:~w", [_Call_Pid, _Call_Request, _Time_Out, erlang:get_stacktrace()]),
            case _Call_Err of
                {timeout, _} -> {error, timeout};
                {noproc, _} -> {error, noproc};
                {normal, _} -> {error, exit};
                _ -> {error, _Call_Err}
            end;
        _Call_Return -> _Call_Return
    end
).
-define(GFCALL(_Call_Pid, _Call_Request), ?GFCALL(_Call_Pid, _Call_Request, 10000)).

%% 未实现的函数请加入下面这个宏到函数体中
-define(NYI, io:format("*** NYI ~p ~p~n", [?MODULE, ?LINE]), exit(nyi)).

%% 将record转换成tuplelist
-define(record_to_tuplelist(Rec, Ref), lists:zip([record_name | record_info(fields, Rec)], tuple_to_list(Ref))).

%% 随机数算法
-define(common_rand_seed(Alg, AlgSeed), rand:seed(Alg, AlgSeed)).
-define(common_rand_seed(AlgSeed), ?common_rand_seed(exs64, AlgSeed)).

%% 获取秒数值或毫秒数值
-define(week_s, 604800).
-define(day_s, 86400).
-define(hour_s, 3600).
-define(half_hour_s, 1800).
-define(minu_s, 60).
-define(week_s(N), (?week_s * (N))).
-define(day_s(N), (?day_s * (N))).
-define(hour_s(N), (?hour_s * (N))).
-define(minu_s(N), (?minu_s * (N))).

-define(week_ms, 604800000).
-define(day_ms, 86400000).
-define(hour_ms, 3600000).
-define(half_hour_ms, 1800000).
-define(minu_ms, 60000).
-define(sec_ms, 1000).
-define(week_ms(N), (?week_ms * (N))).
-define(day_ms(N), (?day_ms * (N))).
-define(hour_ms(N), (?hour_ms * (N))).
-define(minu_ms(N), (?minu_ms * (N))).
-define(sec_ms(N), (?sec_ms * (N))).

%% 获取字节数值
-define(k_b(N), (1024 * (N))).
-define(m_b(N), (1048576 * (N))).
-define(g_b(N), (1073741824 * (N))).
-define(t_b(N), (1099511627776 * (N))).

-define(uint32, 4294967295).
-define(uint16, 65535).
-define(uint8, 255).

%% 类型转换
-define(i2l(I), integer_to_list(I)).
-define(a2l(A), atom_to_list(A)).
-define(b2l(L), binary_to_list(L)).
-define(l2b(L),
        case is_binary(L) of
            false -> list_to_binary(L);
            true -> L
        end
       ).
-define(l2i(L), list_to_integer(L)).
-define(l2t(L), list_to_tuple(L)).
-define(l2a(L), list_to_atom(L)).
-define(t2l(T), tuple_to_list(T)).


-define(i2b(L), ?l2b(?i2l(L))).
-define(b2i(L), ?l2i(?b2l(L))).

%% 召唤如果是verifyios 提审服平台，就从verifyios_all_partners这个宏里取数据随机(这个是英雄对应的item_data物品ID)
-define(verifyios_all_partners, [24000, 24405, 25301, 25405, 26000]).

-endif.
