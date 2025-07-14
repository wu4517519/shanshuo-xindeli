%%----------------------------------------------------
%%  组队竞技场
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(arena_team_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("arena_team.hrl").

%% @doc 请求队伍信息
handle(27200, {}, Role) ->
    arena_team_lib:push_team_list(Role),
    ok;

%% @doc 创建队伍
handle(27201, {Name, LimitLev, LimitPower, IsCheck}, Role) ->
    case arena_team_lib:creat_team(Role, {Name, LimitLev, LimitPower, IsCheck}) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NewRole} ->
            {reply, {?true, ?T("创建队伍成功")}, NewRole}
    end;

%% @doc 申请入队
handle(27202, {Id, Sid}, Role) ->
    case arena_team_lib:join_team(Role, {Id, Sid}) of
        {false, Msg} ->
            {reply, {?false, Msg, Id, Sid}};
        ok ->
            {ok, Role}
    end;

%% @doc 获取申请入队列表
handle(27203, {}, Role) ->
    List = arena_team_lib:team_join_info(Role),
    {reply, {List}};

%% @doc 回应入队申请
handle(27204, {Rid, Sid, Type}, Role) ->
    case arena_team_lib:team_join_apply(Role, {{Rid, Sid}, Type}) of
        {false, Msg} ->
            {reply, {?false, Msg, Rid, Sid}};
        {ok, Msg} ->
            {reply, {?true, Msg, Rid, Sid}};
        ok ->
            {reply, {?true, <<>>, Rid, Sid}}
    end;

%% @doc 邀请入队
handle(27205, {Rid, Sid}, Role) ->
    case arena_team_lib:team_invite(Role, {Rid, Sid}) of
        {false, Msg} ->
            {reply, {?false, Msg, Rid, Sid}};
        {ok, Msg} ->
            {reply, {?true, Msg, Rid, Sid}};
        ok ->
            {reply, {?true, ?T("邀请成功"), Rid, Sid}}
    end;

%% @doc 获取邀请列表
handle(27206, {}, Role) ->
    List = arena_team_lib:team_invite_info(Role),
    {reply, {List}};

%% @doc 回应邀请入队信息
handle(27207, {Tid, Sid, Type}, Role) ->
    case arena_team_lib:team_invite_apply(Role, {Tid, Sid}, Type) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, Msg} ->
            {reply, {?true, Msg}};
        ok ->
            {ok, Role}
    end;

%% @doc 一键清除邀请列表
handle(27208, {}, Role) ->
    arena_team_lib:team_invite_clear(Role),
    {reply, {?true, ?T("已清除邀请列表")}};

%% @doc 搜索队伍
handle(27210, {TeamName}, Role) ->
    case arena_team_lib:search_team_by_name(Role, TeamName) of
        {false, Msg} ->
            {reply, {?false, Msg, []}};
        [] ->
            {reply, {?false, ?T("未查找到指定队伍"), []}};
        List ->
            {reply, {?true, <<>>, List}}
    end;

%% @doc 退队
handle(27211, {}, Role) ->
    case arena_team_lib:team_quit(Role) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        ok ->
            ok
    end;

%% @doc 踢出玩家
handle(27212, {Rid, Sid}, Role) ->
    case arena_team_lib:team_out_role(Role, {Rid, Sid}) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        ok ->
            ok
    end;

%% @doc 移交队长
handle(27213, {Rid, Sid}, Role) ->
    case arena_team_lib:team_change_leader(Role, {Rid, Sid}) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        ok ->
            {reply, {?true, ?T("已移交队长")}}
    end;

%% @doc 红点
handle(27215, {}, Role) ->
    arena_team_member:point(Role),
    ok;

%% @doc 获取申请入队列表
handle(27216, {TeamList}, Role) ->
    case role_misc:check_cd(rpc_27216, 1000) of
        true ->
            case arena_team_lib:join_team_list(Role, [{Tid, TSid} || {Tid, TSid, _Order} <- lists:keysort(3, TeamList)]) of
                {ok, L} ->
                    {reply, {?true, <<>>, L}};
                {false, Msg} ->
                    {reply, {?false, Msg, []}}
            end;
        _ ->
            {reply, {?false, ?T("操作过于频繁"), []}}
    end;

%% @doc 获取队伍简易信息（主界面显示用）
handle(27220, {}, Role) ->
    arena_team_lib:team_info(Role),
    ok;

%% @doc 获取队伍详细信息
handle(27221, {}, Role) ->
    arena_team_lib:team_all_info(Role),
    ok;

%% @doc 排行榜数据
handle(27223, {StartRank, EndRank}, Role) ->
    arena_team_lib:rank_list(Role, StartRank, EndRank),
    ok;

%% @doc 领取次数奖励
handle(27224, {AwardId}, Role) ->
    case arena_team_lib:get_count_award(Role, AwardId) of
        {false, Msg} ->
            {reply, {?false, Msg, AwardId}};
        {ok, NRole} ->
            {reply, {?true, <<>>, AwardId}, NRole}
    end;

%% @doc 修改队伍信息
handle(27225, {LimitLev, LimitPower, IsCheck}, Role) ->
    case arena_team_lib:team_update_info(Role, {LimitLev, LimitPower, IsCheck}) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, Msg} ->
            {reply, {?true, Msg}};
        ok ->
            {reply, {?true, <<>>}}
    end;

%% @doc 修改队伍名
handle(27226, {Name}, Role) ->
    case arena_team_lib:team_rename(Role, Name) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, Msg} ->
            {reply, {?true, Msg}};
        ok ->
            {ok, Role}
    end;

%% @doc 获取推荐玩家
handle(27228, {}, Role) ->
    List = arena_team_lib:team_recommend_list(Role),
    {reply, {List}};

%% @doc 搜索指定玩家
handle(27229, {Name}, Role) ->
    List = arena_team_lib:team_recommend_role(Role, Name),
    {reply, {List}};

%% @doc 报名参赛
handle(27240, {}, Role) ->
    arena_team_action:team_sign(Role),
    ok;

%% @doc 取消报名参赛
handle(27241, {}, Role) ->
    arena_team_action:team_no_sign(Role),
    ok;

%% @doc 调整阵容出场顺序
handle(27242, {PosInfo}, Role) ->
    case arena_team_action:set_pos(Role, [{{Rid, Sid}, Pos, IsHide} || {Rid, Sid, Pos, IsHide} <- PosInfo]) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        _ ->
            {ok, Role}
    end;

%% @doc 获取队伍阵容出场布阵数据
handle(27243, {}, Role) ->
    List = arena_team_action:get_pos_info(Role),
    {reply, {List}};

%% @doc 刷新对手
handle(27250, {}, Role) ->
    case arena_team_action:match(Role) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        _ ->
            {reply, {?true, <<>>}}
    end;

%% @doc 请求对手数据
handle(27251, {}, Role) ->
    arena_team_action:get_rival_info(Role),
    ok;

%% @doc 挑战对手
handle(27252, {Tid, Sid, IsAuto}, Role) ->
    case arena_team_action:combat(Role, {Tid, Sid}, IsAuto) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NewRole} ->
            {reply, {?true, <<>>}, NewRole}
    end;

%% @doc 战报日志
handle(27255, {}, Role) ->
    {reply, {arena_team_db:get_team_log_by_role(Role)}};

%% @doc 战报日志
handle(27256, {LogId}, Role) ->
    L = arena_team_db:get_team_log_by_role(Role),
    PushL =
        case lists:keyfind(LogId, #arena_team_log.id, L) of
            #arena_team_log{replay_list = Replays} ->
                [{Round, ReplayLog, [arena_elite_ver:do_partner_hurt_ver(T) || T <- list_util:keyfind(1, Ext, [])]} || {Round, ReplayLog = #arena_team_replay_info{ext = Ext}} <- Replays];
            _ -> []
        end,
    {reply, {LogId, PushL}};

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
