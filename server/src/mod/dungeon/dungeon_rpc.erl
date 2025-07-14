%%----------------------------------------------------
%  副本RPC
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(dungeon_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("combat.hrl").
-include("dungeon.hrl").

%% 请求剧情副本相关信息
handle(13000, {}, Role) ->
    dungeon:push(Role),
    ok;

%% 制作关卡
handle(13002, {}, Role) ->
    case dungeon:make(Role) of 
        {ok, NRole} ->
            combat_loop:push_loop(NRole, ?COMBAT_TYPE_CHAPTER),
            {reply, {?true, <<>>}, NRole};
        {false, Reason} ->
            {reply, {?false, Reason}}
    end;

%% 挑战领主
handle(13003, {IsAuto}, Role) ->
    case dungeon:combat(Role, IsAuto) of 
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole};
        {false, Reason} ->
            {reply, {?false, Reason}}
    end;

%% 快速战斗
handle(13004, {}, Role) ->
    case date:seconds_to_datetime(date:unixtime()) of  %% 为了防止在0点加载快速作战活动的间隙操作，出现数据对不上的情况，所以加2秒限制
        {_, {0, 0, 0}} ->
            {reply, {?false, <<>>}};
        {_, {0, 0, 1}} ->
            {reply, {?false, <<>>}};
        {_, {0, 0, 2}} ->
            {reply, {?false, <<>>}};
        _ ->
            role:send_buff_begin(),
            case dungeon:fast_combat(Role) of
                {ok, NRole} ->
                    role:send_buff_flush(),
                    {reply, {?true, <<>>}, NRole};
                {false, Reason} ->
                    role:send_buff_clean(),
                    {reply, {?false, Reason}}
            end
    end;

%% %% 扫荡关卡
%% handle(13005, {DunId, Num}, Role) ->
%%     case dungeon:auto(Role, DunId, Num) of 
%%         {ok, NRole, Num1, Items} ->
%%             {reply, {?true, <<>>, DunId, Num1, Items}, NRole};
%%         {false, Reason} ->
%%             {reply, {?false, Reason, DunId, Num, []}}
%%     end;

%% 剧情副本常规信息
handle(13006, {}, Role) ->
    dungeon:push_base(Role),
    ok;

%% 通关奖励展示
handle(13008, {}, Role) ->
    dungeon:push_ext_reward(Role),
    ok;

%% 领取通关奖励
handle(13009, {Id}, Role) ->
    case dungeon:get_ext_reward(Role, Id) of 
        {false, Reason} ->
            {reply, {?false, Reason, Id}};
        {ok, NRole} ->
            {reply, {?true, <<>>, Id}, NRole}
    end;

%% BUFF信息获取
handle(13011, {}, Role) ->
    dungeon:push_buff(Role),
    ok;

%% %% 请求剧情章节奖励信息
%% handle(13012, {}, #role{m_dungeon = #m_dungeon{chapter_awrads = L}}) ->
%%     {reply, {L}};
%% 
%% %% 请求剧情章节奖励信息
%% handle(13014, {ChapterId, AwardId}, Role) ->
%%     case dungeon:get_chapter_award(Role, ChapterId, AwardId) of
%%         {ok, NRole, Status} ->
%%             {reply, {?true, <<>>, ChapterId, AwardId, Status}, NRole};
%%         {false, Msg, Status} ->
%%             {reply, {?false, Msg, ChapterId, AwardId, Status}}
%%     end;
%% 
%% 副本录像信息
handle(13015, {DunId}, _Role ) ->
    List = dungeon_mgr:get_relay_by_dun(DunId),
    {reply, {List}};

%% 副本挂机奖励
handle(13017, {}, Role) ->
    dungeon:push_hook(Role),
    ok;

%% 领取挂机奖励
handle(13018, {}, Role) ->
    case dungeon:get_hook(Role) of 
        {false, Reason} ->
            {reply, {?false, Reason}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 获取推图超越全服玩家百分比
handle(13020, {}, Role) ->
    case role_misc:check_cd(dungeon_id_rank, 5000) of
        false ->
            case get(dungeon_id_rank) of
                undefined ->
                    Rank = dungeon_mgr:get_role_rank(Role#role.id),
                    put(dungeon_id_rank, Rank),
                    {reply, {Rank}};
                Rank ->
                    Rank
            end;
        _ ->
            Rank = dungeon_mgr:get_role_rank(Role#role.id),
            put(dungeon_id_rank, Rank),
            {reply, {Rank}}
    end;

%% 宝石副本信息
handle(13030, {}, Role) ->
    dungeon_stone:push(Role),
    ok;

%% 挑战宝石副本
handle(13031, {Id}, Role) ->
    case role_misc:check_cd(rpc_13031, 2000) of
        false ->
            {reply, {?false, ?T("操作过频繁")}};
        true ->
            case dungeon_stone:combat(Role, Id) of 
                {ok, NRole} ->
                    {reply, {?true, <<>>}, NRole};
                {false, Reason} ->
                    {reply, {?false, Reason}}
            end 
    end;

%% 扫荡宝石副本
handle(13032, {Id}, Role) ->
    case dungeon_stone:hook(Role, Id) of 
        {ok, NRole} ->
            {reply, {?true, <<>>, Id}, NRole};
        {false, Reason} ->
            {reply, {?false, Reason, Id}}
    end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
