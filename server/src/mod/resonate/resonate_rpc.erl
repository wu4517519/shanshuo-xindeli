%%----------------------------------------------------
%%  共鸣石碑协议模块
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(resonate_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("resonate.hrl").
-include("var.hrl").

%% 共鸣石碑信息
handle(26400, _Data, Role) ->
    resonate_lib:info(Role),
    ok;

%%%% 共鸣石碑上阵/下阵
%%handle(26401, {Pos, PartnerId, Type}, Role) ->
%%    case resonate_lib:set_pos(Role, Pos, PartnerId, Type) of
%%        {false, Msg} ->
%%            {reply, {?false, Msg}};
%%        {ok, NRole} ->
%%            {reply, {?true, <<>>}, NRole}
%%    end;

%% 共鸣石碑升级
handle(26402, {}, Role) ->
    case resonate_lib:lev_up(Role) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 共鸣石碑提炼信息
handle(26410, _Data, Role) ->
    resonate_extract:info(Role),
    ok;

%% 设置共鸣石碑提炼
handle(26411, {AllNum}, Role) ->
    case resonate_extract:extract_start(Role, AllNum) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 取消共鸣石碑提炼
handle(26412, {}, Role) ->
    case resonate_extract:extract_stop(Role) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 共鸣石碑提炼收获
handle(26413, {}, Role) ->
    case resonate_extract:extract_award(Role) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 共鸣石碑提炼点击红点
handle(26414, {}, Role) ->
    NewRole = resonate_extract:point(Role),
    {ok, NewRole};

%% 共鸣赋能信息
handle(26420, {}, Role) ->
    partner_resonate:push_base_info(Role),
    ok;

%% 共鸣赋能
handle(26421, {PartnerId, SkillIds}, Role) ->
    case partner_resonate:partner_resonate(Role, PartnerId, SkillIds) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 所有已学习的技能
handle(26422, {}, Role) ->
    partner_resonate:push_all_skills(Role),
    ok;

%% %% 共鸣赋能
handle(26423, {PartnerId, SkillIds}, Role) ->
    case partner_resonate:calc_resonate_partner_power(Role, PartnerId, SkillIds) of
        {false, _Msg} ->
            {reply, {PartnerId, 0}};
        {ok, Power} ->
            {reply, {PartnerId, Power}}
    end;

%% 水晶信息
handle(26425, _Data, Role) ->
    cystal_resonate:info(Role),
    ok;

%% 放入共鸣英雄
handle(26426, {PartnerId, Pos}, Role) ->
    case cystal_resonate:put_resonate(Role, PartnerId, Pos) of
        {false, Msg} ->
            erase(partner_attr_update),
            {reply, {?false, Msg}};
        {ok, NRole} ->
            erase(partner_attr_update),
            {reply, {?true, <<>>}, NRole}
    end;

%% 卸下共鸣英雄
handle(26427, {PartnerId, Pos}, Role) ->
    case cystal_resonate:fetch_resonate(Role, PartnerId, Pos) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 刷新槽位冷却时间
handle(26428, {Pos}, Role) ->
    case cystal_resonate:flush_cool(Role, Pos) of
        {false, Msg} ->
            {reply, {?false, Msg, Pos}};
        {ok, NRole} ->
            {reply, {?true, <<>>, Pos}, NRole}
    end;

%% 解锁共鸣槽位
handle(26429, {Pos, Type}, Role) ->
    case cystal_resonate:unlock_pos(Role, Pos, Type) of
        {false, Msg} ->
            {reply, {?false, Msg, Pos}};
        {ok, NRole} ->
            {reply, {?true, <<>>, Pos}, NRole}
    end;

%% 水晶升级
handle(26430, {}, Role) ->
    case cystal_resonate:cystal_lev_up(Role) of
        {false, Msg} ->
            erase(partner_attr_update),
            {reply, {?false, Msg}};
        {ok, NRole} ->
            erase(partner_attr_update),
            {reply, {?true, <<>>}, NRole}
    end;

%% 请求水晶升级后的供奉英雄总战力
handle(26431, {}, Role) ->
    case cystal_resonate:cystal_lev_up_power(Role) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, Power} ->
            {reply, {?true, <<>>, Power}}
    end;

%% 水晶突破
handle(26432, {}, Role) ->
    case cystal_resonate:cystal_break(Role) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
