%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2018, liwl
%%% @doc
%%% 头像框
%%% @end
%%% Created : 18 May 2018 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------

%% 版本号
-define(m_honor_ver, 1).                        % 角色称号版本号
-define(honor_ver, 1).                          % 称号版本号

%% 角色聊天数据
-record(m_honor, {
            %% 版本号
            ver = ?m_honor_ver
            %% 当前称号
            , used = 0
            %% 称号列表[#honor{}]
            , list = []
           }
       ).

%% 称号数据
-record(honor, {
            %% 版本号
            ver = ?honor_ver
            %% 基础Id
            , base_id = 0
            %% 过期时间
            , expire_time = 0
           }
       ).

%% 称号配置数据
-record(honor_data, {
            %% 基础Id
            base_id = 0
            %% 名称
            , name = <<>>
            %% 组
            , group = 0
            %% 激活消耗
            , loss = []
            %% 是否面板激活
            , is_panel = 0
            %% 时效类型
            , expire_type = 0
            %% 过期时间
            , expire_time = 0
            %% 时效叠加类型
            , overlap = 0
            %% 属性
            , attr = []
            %% 属性
            , add_exp = 0
            %% 动态称号
            ,dynamic = 0
           }
       ).


%% 全服称号管理ETS
-record(honor_info, {
        %% 键
        key                 :: atom()
        %% 获得者 {RIds, HonorId} 
        ,list = []          :: list()
        %% 结束时间
        ,end_time = 0       :: non_neg_integer()
    }
).
